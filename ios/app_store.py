#!/usr/bin/env python3
"""Asks App Store Connect about the game, and invites the account holder to TestFlight.

  app_store.py check    does the key work, is the app there, which builds are ready (changes nothing)
  app_store.py invite   waits for the newest build, then adds the account holder to an internal test group

Runs in GitHub Actions. The log of a public repository can be read by everyone, so no name, e-mail
address or key is ever printed. Needs: KEY_ID, ISSUER_ID, KEY_P8, BUNDLE_ID, for invite BUILD_NUMBER.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

BASE = "https://api.appstoreconnect.apple.com/v1"
GROUP = "Ekip"
WAIT_MINUTES = 60


def call(method, path, body=None, query=None, allow=()):
    """allow: status codes that come back as (code, None) instead of ending the run."""
    now = int(time.time())
    token = jwt.encode({"iss": os.environ["ISSUER_ID"].strip(), "iat": now, "exp": now + 600,
                        "aud": "appstoreconnect-v1"}, os.environ["KEY_P8"].strip() + "\n",
                       algorithm="ES256", headers={"kid": os.environ["KEY_ID"].strip()})
    url = BASE + path + ("?" + urllib.parse.urlencode(query) if query else "")
    request = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
                                     headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=60) as answer:
            raw = answer.read()
            return answer.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        if error.code in allow:
            return error.code, None
        # Only the code words: the long texts can quote what was sent.
        try:
            found = json.load(error)["errors"]
            for one in list(found):
                for path_name, more in ((one.get("meta") or {}).get("associatedErrors") or {}).items():
                    found += [{"code": path_name.split("/")[2] + " " + m.get("code", "?") + " " +
                               str((m.get("source") or {}).get("pointer", ""))} for m in more]
            codes = ", ".join(one.get("code", "?") for one in found)
        except (ValueError, KeyError):
            codes = "?"
        sys.exit("::error::%s %s: HTTP %d (%s)" % (method, path.split("/")[1], error.code, codes))


def find_app():
    want = os.environ["BUNDLE_ID"]
    for one in call("GET", "/apps", query={"filter[bundleId]": want, "limit": 20})[1]["data"]:
        if one["attributes"]["bundleId"] == want:
            return one["id"]
    sys.exit("::error::The key works, but there is no app with this bundle id")


def builds(app):
    return call("GET", "/builds", query={"filter[app]": app, "sort": "-uploadedDate", "limit": 5})[1]["data"]


def show(build):
    a = build["attributes"]
    print("build %s: %s, encryption answer: %s" % (a["version"], a["processingState"], a["usesNonExemptEncryption"]))


def invite(app):
    number = os.environ.get("BUILD_NUMBER", "")
    build = None
    for _ in range(WAIT_MINUTES * 2):
        build = next((one for one in builds(app) if one["attributes"]["version"] == number), None)
        if build and build["attributes"]["processingState"] != "PROCESSING":
            break
        time.sleep(30)
    if not build:
        sys.exit("::error::Build %s did not appear" % number)
    show(build)
    if build["attributes"]["processingState"] != "VALID":
        sys.exit("::error::The build is not ready")

    groups = call("GET", "/betaGroups", query={"filter[app]": app, "limit": 50})[1]["data"]
    group = next((g["id"] for g in groups if g["attributes"]["isInternalGroup"] and g["attributes"]["name"] == GROUP), None)
    if not group:
        group = call("POST", "/betaGroups", {"data": {"type": "betaGroups",
            "attributes": {"name": GROUP, "isInternalGroup": True, "hasAccessToAllBuilds": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})[1]["data"]["id"]
        print("internal group made")

    users = call("GET", "/users", query={"filter[roles]": "ACCOUNT_HOLDER", "limit": 5})[1]["data"]
    if len(users) != 1:
        sys.exit("::error::Expected one account holder, found %d" % len(users))
    who = users[0]["attributes"]
    in_group = {"data": [{"type": "betaGroups", "id": group}]}
    code, made = call("POST", "/betaTesters", {"data": {"type": "betaTesters",
        "attributes": {"email": who["username"], "firstName": who["firstName"], "lastName": who["lastName"]},
        "relationships": {"betaGroups": in_group}}}, allow=(409,))
    if code == 409:
        found = call("GET", "/betaTesters", query={"filter[email]": who["username"], "limit": 5})[1]["data"]
        if not found:
            sys.exit("::error::The tester could not be added")
        tester = found[0]["id"]
        call("POST", "/betaGroups/%s/relationships/betaTesters" % group,
             {"data": [{"type": "betaTesters", "id": tester}]}, allow=(409,))
    else:
        tester = made["data"]["id"]
    inside = call("GET", "/betaGroups/%s/betaTesters" % group, query={"limit": 50})[1]["data"]
    mine = next((one for one in inside if one["id"] == tester), None)
    if not mine:
        sys.exit("::error::The account holder is not in the group")
    print("account holder is in the group, state: %s" % mine["attributes"].get("state"))
    code, _ = call("POST", "/betaTesterInvitations", {"data": {"type": "betaTesterInvitations", "relationships": {
        "app": {"data": {"type": "apps", "id": app}},
        "betaTester": {"data": {"type": "betaTesters", "id": tester}}}}}, allow=(409, 422))
    print("invitation mail: %s" % ("sent" if code in (200, 201) else "not sent by hand (HTTP %d)" % code))


def main():
    app = find_app()
    print("key works, app found")
    if sys.argv[1] == "invite":
        invite(app)
        return
    found = builds(app)
    print("no builds yet" if not found else "")
    for one in found:
        show(one)


if __name__ == "__main__":
    main()
