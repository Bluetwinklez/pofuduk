#!/usr/bin/env python3
"""The game's page in the App Store: what is still missing, its pictures and films, and handing it in.

  store_page.py status   what the page holds and what is empty (changes nothing)
  store_page.py media    puts store/ios/screens and the films in FILMS on the page, instead of what is there
  store_page.py submit   picks build BUILD_NUMBER and hands the version to Apple's review
  store_page.py update   prepares VERSION with BUILD_NUMBER and release notes
  Add --dry-run to preview changes using live reads.

Runs in GitHub Actions, whose log everyone can read: texts, names and addresses are never printed, only
whether a field is filled. Needs what app_store.py needs.
"""
import glob
import hashlib
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

from app_store import builds, call as api_call, find_app, show

PICTURES = {"APP_IPHONE_67": "store/ios/screens/iphone_6_9", "APP_IPAD_PRO_3GEN_129": "store/ios/screens/ipad_13"}
FILMS = {"IPHONE_67": "films/preview_iphone.mp4", "IPAD_PRO_3GEN_129": "films/preview_ipad.mp4"}
EDITABLE = ("PREPARE_FOR_SUBMISSION", "REJECTED", "METADATA_REJECTED", "DEVELOPER_REJECTED", "INVALID_BINARY")
LIVE = ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")
DRY_RUN = False


def call(method, path, body=None, **options):
    if not DRY_RUN or method == "GET":
        return api_call(method, path, body, **options)
    # Show the operation and fields, never the payload or account identifiers.
    parts = path.split("/")
    if len(parts) > 2:
        parts[2] = "{id}"
    route = "/".join(parts)
    data = (body or {}).get("data", {})
    fields = data.get("attributes", {})
    if method == "POST" and path == "/appStoreVersions":
        fields = ["platform=IOS", "versionString=" + fields["versionString"], "releaseType=AFTER_APPROVAL"]
    print("dry-run: %s %s %s" % (method, route, ", ".join(fields)))
    return 200, {"data": {"id": "planned"}}


def get(path, **query):
    return call("GET", path, query={k.replace("_", "[", 1) + "]" if k.startswith("filter_") else k: v
                                    for k, v in query.items()})[1]


def pages(path, **query):
    while True:
        page = get(path, **query)
        yield from page["data"]
        link = page.get("links", {}).get("next")
        if not link:
            return
        url = urllib.parse.urlsplit(link)
        path = url.path.removeprefix("/v1")
        query = dict(urllib.parse.parse_qsl(url.query))


def version_key(number):
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}", number):
        sys.exit("::error::Invalid version number")
    return tuple(map(int, number.split("."))) + (0,) * (2 - number.count("."))


def versions(app):
    found = list(pages("/apps/%s/appStoreVersions" % app, filter_platform="IOS", limit=50))
    if not found:
        sys.exit("::error::No version on the page")
    return sorted(found, key=lambda item: version_key(item["attributes"]["versionString"]), reverse=True)


def version_of(app):
    found = versions(app)
    active = EDITABLE + ("WAITING_FOR_REVIEW", "IN_REVIEW", "READY_FOR_REVIEW", "PENDING_DEVELOPER_RELEASE")
    return next((item for item in found if item["attributes"]["appStoreState"] in active), found[0])


def locales(version):
    return list(pages("/appStoreVersions/%s/appStoreVersionLocalizations" % version["id"], limit=20))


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
            print("  %s: %d (%s)" % (one["attributes"][key], len(items), ", ".join(map(state, items))))


def filled(attributes, names):
    return ", ".join("%s %s" % (n, "yes" if attributes.get(n) not in (None, "") else "NO") for n in names)


def status(app):
    found = versions(app)
    version = found[0]
    for older in found[1:]:
        attrs = older["attributes"]
        print("version %s: %s" % (attrs["versionString"], attrs["appStoreState"]))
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
            print("  %s: %s" % (one["attributes"]["locale"], filled(one["attributes"], ("name", "subtitle", "privacyPolicyUrl"))))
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
    if DRY_RUN:
        print("dry-run: upload file using reserved upload operations")
    operations = [] if DRY_RUN else made["attributes"]["uploadOperations"]
    for part in operations:
        piece = raw[part["offset"]:part["offset"] + part["length"]]
        request = urllib.request.Request(part["url"], method=part["method"], data=piece,
                                         headers={h["name"]: h["value"] for h in part["requestHeaders"]})
        urllib.request.urlopen(request, timeout=300).read()
    call("PATCH", "/%s/%s" % (kind, made["id"]), {"data": {"type": kind, "id": made["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(raw).hexdigest()}}})
    if not DRY_RUN:
        print("  sent file")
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
        old_items = [] if owner == "planned" else get("/%s/%s/%s" % (kind, owner, inner), limit=20)["data"]
        for old in old_items:
            call("DELETE", "/%s/%s" % (inner, old["id"]))
        print(sort)
        sent += [upload(inner, kind, owner, path) for path in files]
    if DRY_RUN:
        return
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
        if not DRY_RUN:
            media_lines(locale)


def update_build(app, number, wanted):
    for attempt in range(120):
        candidates = pages("/builds", filter_app=app, filter_version=number, limit=50)
        for build in candidates:
            train = get("/builds/%s/preReleaseVersion" % build["id"])["data"]["attributes"]
            if train["version"] != wanted or train.get("platform", "IOS") != "IOS":
                continue
            processing = build["attributes"]["processingState"]
            if processing == "VALID":
                return build
            if processing != "PROCESSING":
                sys.exit("::error::Build processing failed")
        if DRY_RUN:
            break
        if attempt < 119:
            time.sleep(30)
    sys.exit("::error::No processed build for this version")


def update(app):
    wanted = os.environ.get("VERSION", "")
    number = os.environ.get("BUILD_NUMBER", "")
    target = version_key(wanted)
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}", number):
        sys.exit("::error::Invalid build number")
    found = versions(app)
    version = found[0]
    attrs = version["attributes"]
    create = attrs["appStoreState"] in LIVE
    if create:
        if target <= version_key(attrs["versionString"]):
            sys.exit("::error::Expected a newer version")
    elif attrs["appStoreState"] not in EDITABLE or attrs["versionString"] != wanted:
        sys.exit("::error::The newest version is neither live nor the requested editable version")
    elif len(found) == 1:
        sys.exit("::error::The first version cannot have release notes")

    notes = Path(__file__).resolve().parents[1] / "store/ios/whats_new_en.md"
    text = notes.read_text(encoding="utf-8").strip()
    if not text or len(text) >= 600:
        sys.exit("::error::Expected release notes under 600 characters")
    build = update_build(app, number, wanted)
    print("version %s, build %s" % (wanted, number))
    if create:
        version = call("POST", "/appStoreVersions", {"data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "IOS", "versionString": wanted, "releaseType": "AFTER_APPROVAL"},
            "relationships": {"app": {"data": {"type": "apps", "id": app}}}
        }})[1]["data"]

    kind = "appStoreVersionLocalizations"
    if create and DRY_RUN:
        print("dry-run: PATCH /appStoreVersionLocalizations/{id} whatsNew (each new localization)")
    else:
        languages = locales(version)
        if not languages:
            sys.exit("::error::No localizations yet. Retry when they appear")
        for locale in languages:
            if locale["attributes"].get("whatsNew") != text:
                call("PATCH", "/%s/%s" % (kind, locale["id"]), {"data": {
                    "type": kind, "id": locale["id"], "attributes": {"whatsNew": text}
                }})

    path = "/appStoreVersions/%s" % version["id"]
    current = None
    if not create:
        _, result = call("GET", path + "/build", allow=(404,))
        current = (result or {}).get("data")
    if not current or current["id"] != build["id"]:
        call("PATCH", path + "/relationships/build", {"data": {"type": "builds", "id": build["id"]}})
    if not DRY_RUN:
        print("Update prepared")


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
    if review == "planned" or not get("/reviewSubmissions/%s/items" % review)["data"]:
        call("POST", "/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
            "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": review}},
            "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}}}}})
    call("PATCH", "/reviewSubmissions/%s" % review, {"data": {"type": "reviewSubmissions", "id": review,
                                                              "attributes": {"submitted": True}}})
    if DRY_RUN:
        return
    time.sleep(10)
    print("handed in, state: %s" % version_of(app)["attributes"]["appStoreState"])


if __name__ == "__main__":
    DRY_RUN = "--dry-run" in sys.argv[1:]
    modes = {"status": status, "media": media, "submit": submit, "update": update}
    modes[sys.argv[1]](find_app())
