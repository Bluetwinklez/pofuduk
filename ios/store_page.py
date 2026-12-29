#!/usr/bin/env python3
"""The game's page in the App Store: what is still missing, its pictures and films, and handing it in.

  store_page.py status   what the page holds and what is empty (changes nothing)
  store_page.py media    puts store/ios/screens and the films in FILMS on the page, instead of what is there
  store_page.py submit   picks build BUILD_NUMBER and hands the version to Apple's review

Runs in GitHub Actions, whose log everyone can read: texts, names and addresses are never printed, only
whether a field is filled. Needs what app_store.py needs.
"""
import glob
import hashlib
import os
import sys
import time
import urllib.request

from app_store import builds, call, find_app, show

PICTURES = {"APP_IPHONE_67": "store/ios/screens/iphone_6_9", "APP_IPAD_PRO_3GEN_129": "store/ios/screens/ipad_13"}
FILMS = {"IPHONE_67": "films/preview_iphone.mp4", "IPAD_PRO_3GEN_129": "films/preview_ipad.mp4"}
EDITABLE = ("PREPARE_FOR_SUBMISSION", "REJECTED", "METADATA_REJECTED", "DEVELOPER_REJECTED", "INVALID_BINARY")


def get(path, **query):
    return call("GET", path, query={k.replace("_", "[", 1) + "]" if k.startswith("filter_") else k: v
                                    for k, v in query.items()})[1]


def version_of(app):
    found = get("/apps/%s/appStoreVersions" % app, limit=5)["data"]
    if not found:
        sys.exit("::error::No version on the page")
    return found[0]


def locales(version):
    return get("/appStoreVersions/%s/appStoreVersionLocalizations" % version["id"], limit=20)["data"]


def sets(locale, kind):
    return get("/appStoreVersionLocalizations/%s/%s" % (locale["id"], kind), limit=50)["data"]


def state(item):
    a = item["attributes"]
    return ((a.get("assetDeliveryState") or a.get("videoDeliveryState") or {}).get("state")) or "?"


def media_lines(locale):
    for kind, inner, key in (("appScreenshotSets", "appScreenshots", "screenshotDisplayType"),
                             ("appPreviewSets", "appPreviews", "previewType")):
        for one in sets(locale, kind):
            items = get("/%s/%s/%s" % (kind, one["id"], inner), limit=20)["data"]
            print("  %s: %d (%s)" % (one["attributes"][key], len(items),
                                     ", ".join(i["attributes"]["fileName"] + " " + state(i) for i in items)))


def filled(attributes, names):
    return ", ".join("%s %s" % (n, "yes" if attributes.get(n) not in (None, "") else "NO") for n in names)


def status(app):
    version = version_of(app)
    a = version["attributes"]
    print("version %s: %s, release: %s, copyright: %s" % (a["versionString"], a["appStoreState"], a["releaseType"],
                                                           "yes" if a.get("copyright") else "NO"))
    for locale in locales(version):
        print("texts %s: %s" % (locale["attributes"]["locale"], filled(locale["attributes"],
              ("description", "keywords", "supportUrl", "marketingUrl", "promotionalText"))))
        words = " ".join(str(locale["attributes"].get(n) or "") for n in ("description", "keywords", "promotionalText", "supportUrl"))
        print("  length %d, old name in it: %s, ads in it: %s" % (len(words), "yes" if "pofuduk " in words.lower() else "no",
              "yes" if any(w in words.lower() for w in ("reklam", " ads", "advert")) else "no"))
        media_lines(locale)
    code, build = call("GET", "/appStoreVersions/%s/build" % version["id"], allow=(404,))
    if build and build.get("data"):
        show(build["data"])
    else:
        print("build on the page: NO")
    code, detail = call("GET", "/appStoreVersions/%s/appStoreReviewDetail" % version["id"], allow=(404,))
    if detail and detail.get("data"):
        print("review contact: " + filled(detail["data"]["attributes"], ("contactFirstName", "contactLastName",
              "contactPhone", "contactEmail", "notes")))
        print("sign-in required: %s" % detail["data"]["attributes"].get("demoAccountRequired"))
    else:
        print("review contact: NO")
    print("content rights: %s" % get("/apps/%s" % app)["data"]["attributes"].get("contentRightsDeclaration"))
    for info in get("/apps/%s/appInfos" % app)["data"]:
        print("app info: age rating %s" % info["attributes"].get("appStoreAgeRating"))
        code, category = call("GET", "/appInfos/%s/primaryCategory" % info["id"], allow=(404,))
        print("  category: %s" % ((category or {}).get("data") or {}).get("id"))
        for one in get("/appInfos/%s/appInfoLocalizations" % info["id"])["data"]:
            print("  %s, %s: %s" % (one["attributes"]["locale"], one["attributes"].get("name"), filled(one["attributes"], ("name", "subtitle", "privacyPolicyUrl"))))
    for one in get("/reviewSubmissions", filter_app=app, filter_platform="IOS", limit=5)["data"]:
        print("review: %s, handed in: %s" % (one["attributes"]["state"], one["attributes"].get("submittedDate")))
    print("newest builds:")
    for one in builds(app):
        show(one)


def upload(kind, owner_kind, owner, path, extra=None):
    with open(path, "rb") as file:
        raw = file.read()
    made = call("POST", "/" + kind, {"data": {"type": kind,
        "attributes": dict({"fileName": os.path.basename(path), "fileSize": len(raw)}, **(extra or {})),
        "relationships": {owner_kind[:-1]: {"data": {"type": owner_kind, "id": owner}}}}})[1]["data"]
    for part in made["attributes"]["uploadOperations"]:
        piece = raw[part["offset"]:part["offset"] + part["length"]]
        request = urllib.request.Request(part["url"], method=part["method"], data=piece,
                                         headers={h["name"]: h["value"] for h in part["requestHeaders"]})
        urllib.request.urlopen(request, timeout=300).read()
    call("PATCH", "/%s/%s" % (kind, made["id"]), {"data": {"type": kind, "id": made["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(raw).hexdigest()}}})
    print("  sent %s" % os.path.basename(path))
    return made["id"]


def replace(locale, kind, inner, key, wanted):
    """wanted: display type -> list of files. Sets of the same sort (iPhone, iPad) that are not wanted go away."""
    have = {one["attributes"][key]: one["id"] for one in sets(locale, kind)}
    sent = []
    for sort, files in wanted.items():
        owner = have.get(sort)
        if not owner:
            owner = call("POST", "/" + kind, {"data": {"type": kind, "attributes": {key: sort}, "relationships": {
                "appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": locale["id"]}}}}})[1]["data"]["id"]
        for old in get("/%s/%s/%s" % (kind, owner, inner), limit=20)["data"]:
            call("DELETE", "/%s/%s" % (inner, old["id"]))
        print(sort)
        sent += [upload(inner, kind, owner, path) for path in files]
    waiting = list(sent)
    for _ in range(80):
        states = {i: state(get("/%s/%s" % (inner, i))["data"]) for i in waiting}
        if any(s == "FAILED" for s in states.values()):
            sys.exit("::error::Apple refused a file")
        waiting = [i for i, s in states.items() if s != "COMPLETE"]
        if not waiting:
            break
        time.sleep(15)
    print("%s: %d ready, %d still being read by Apple" % (inner, len(sent) - len(waiting), len(waiting)))
    if not waiting:
        for sort, owner in have.items():
            if sort not in wanted:
                call("DELETE", "/%s/%s" % (kind, owner))
                print("old set %s removed" % sort)


def media(app):
    version = version_of(app)
    if version["attributes"]["appStoreState"] not in EDITABLE:
        sys.exit("::error::The page cannot be changed now: " + version["attributes"]["appStoreState"])
    pictures = {sort: sorted(glob.glob(folder + "/*.png")) for sort, folder in PICTURES.items()}
    if any(len(files) != 8 for files in pictures.values()) or not all(os.path.exists(f) for f in FILMS.values()):
        sys.exit("::error::A picture or film is missing")
    for locale in locales(version):
        print("language " + locale["attributes"]["locale"])
        replace(locale, "appScreenshotSets", "appScreenshots", "screenshotDisplayType", pictures)
        replace(locale, "appPreviewSets", "appPreviews", "previewType", {s: [f] for s, f in FILMS.items()})
        media_lines(locale)


def submit(app):
    number = os.environ.get("BUILD_NUMBER", "")
    build = next((one for one in builds(app) if one["attributes"]["version"] == number), None)
    if not build or build["attributes"]["processingState"] != "VALID":
        sys.exit("::error::Build %s is not ready" % number)
    version = version_of(app)
    if version["attributes"]["appStoreState"] not in EDITABLE:
        sys.exit("::error::The page cannot be handed in now: " + version["attributes"]["appStoreState"])
    # The number on the page has to be the number inside the build.
    inside = get("/builds/%s/preReleaseVersion" % build["id"])["data"]["attributes"]["version"]
    if inside != version["attributes"]["versionString"]:
        call("PATCH", "/appStoreVersions/%s" % version["id"], {"data": {"type": "appStoreVersions", "id": version["id"],
                                                                      "attributes": {"versionString": inside}}})
        print("version on the page is now " + inside)
    call("PATCH", "/appStoreVersions/%s/relationships/build" % version["id"],
         {"data": {"type": "builds", "id": build["id"]}})
    print("build %s is on the page" % number)
    open_one = get("/reviewSubmissions", filter_app=app, filter_platform="IOS", filter_state="READY_FOR_REVIEW", limit=5)["data"]
    if open_one:
        review = open_one[0]["id"]
    else:
        review = call("POST", "/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})[1]["data"]["id"]
    if not get("/reviewSubmissions/%s/items" % review)["data"]:
        call("POST", "/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
            "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": review}},
            "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}}}}})
    call("PATCH", "/reviewSubmissions/%s" % review, {"data": {"type": "reviewSubmissions", "id": review,
                                                              "attributes": {"submitted": True}}})
    time.sleep(10)
    print("handed in, state: %s" % version_of(app)["attributes"]["appStoreState"])


if __name__ == "__main__":
    {"status": status, "media": media, "submit": submit}[sys.argv[1]](find_app())
