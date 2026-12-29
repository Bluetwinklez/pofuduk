import io
import os
import sys
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

with patch.dict(sys.modules, {"jwt": object()}):
    import store_page as page


def version(number, state):
    return {"id": number, "attributes": {"versionString": number, "appStoreState": state,
                                         "releaseType": "AFTER_APPROVAL"}}


class StorePageTests(unittest.TestCase):
    def setUp(self):
        self.versions = [version("1.0.0", "READY_FOR_SALE")]
        self.languages = [{"id": str(i), "attributes": {}} for i in range(2)]
        self.processing = ["VALID"]
        self.train = "1.1.0"
        self.attached = None
        self.writes = []
        self.enterContext(patch.dict(os.environ, VERSION="1.1.0", BUILD_NUMBER="12"))
        self.enterContext(patch.object(page, "api_call", self.fake))
        self.enterContext(patch.object(page, "builds", return_value=[]))
        self.sleep = self.enterContext(patch.object(page.time, "sleep"))
        self.log = self.enterContext(redirect_stdout(io.StringIO()))

    def fake(self, method, path, body=None, **options):
        if method == "GET":
            if path.endswith("/appStoreVersions"):
                return 200, {"data": self.versions}
            if path.endswith("/appStoreVersionLocalizations"):
                return 200, {"data": self.languages}
            if path == "/builds":
                self.assertEqual(options["query"]["filter[version]"], "12")
                return 200, {"data": [{"id": "build", "attributes": {"processingState": self.processing.pop(0)}}]}
            if path.endswith("/preReleaseVersion"):
                return 200, {"data": {"attributes": {"version": self.train, "platform": "IOS"}}}
            if path.endswith("/build"):
                return 200, {"data": self.attached}
            if path == "/apps/app":
                return 200, {"data": {"attributes": {}}}
            if path.endswith("/appStoreReviewDetail"):
                return 404, None
            if path.endswith("/appInfos") or path == "/reviewSubmissions":
                return 200, {"data": []}
            self.fail("Unexpected read")
        data = body["data"]
        self.writes.append((method, path))
        if path == "/appStoreVersions":
            self.assertEqual(data["attributes"], {"platform": "IOS", "versionString": "1.1.0",
                                                  "releaseType": "AFTER_APPROVAL"})
            self.versions.append(version("1.1.0", "PREPARE_FOR_SUBMISSION"))
            return 201, {"data": self.versions[-1]}
        if path.startswith("/appStoreVersionLocalizations/"):
            self.languages[int(data["id"])]["attributes"].update(data["attributes"])
        elif path == "/appStoreVersions/1.1.0/relationships/build":
            self.attached = data
        else:
            self.fail("Unexpected write")
        return 200, {}

    def test_create_wait_and_repeat(self):
        self.processing = ["PROCESSING", "VALID", "VALID"]
        page.update("app")
        self.sleep.assert_called_once_with(30)
        self.assertEqual(self.attached, {"type": "builds", "id": "build"})
        self.assertEqual(len(self.writes), 4)
        for locale in self.languages:
            self.assertIn("eight levels", locale["attributes"]["whatsNew"])
        page.update("app")
        self.assertEqual(len(self.writes), 4)

    def test_refusals(self):
        for state in ("IN_REVIEW", "WAITING_FOR_REVIEW", "PREPARE_FOR_SUBMISSION"):
            self.versions = [version("1.1.0", state)]
            with self.assertRaises(SystemExit):
                page.update("app")
        self.versions = [version("1.0.0", "READY_FOR_DISTRIBUTION"), version("1.2.0", "REJECTED")]
        with self.assertRaises(SystemExit):
            page.update("app")
        self.assertFalse(self.writes)

    def test_dry_run(self):
        self.versions[0]["attributes"]["appStoreState"] = "READY_FOR_DISTRIBUTION"
        with patch.object(page, "DRY_RUN", True):
            page.update("app")
        self.assertFalse(self.writes)
        for field in ("POST /appStoreVersions", "whatsNew", "relationships/build"):
            self.assertIn(field, self.log.getvalue())

    def test_wrong_train(self):
        self.train = "1.0.0"
        with patch.object(page, "DRY_RUN", True), self.assertRaises(SystemExit):
            page.update("app")
        self.assertFalse(self.writes)

    def test_selection_and_status(self):
        self.versions = [version("1.9.0", "READY_FOR_SALE"), version("1.10.0", "IN_REVIEW")]
        self.languages = []
        self.assertEqual(page.version_of("app"), self.versions[1])
        page.status("app")
        self.assertIn("1.9.0: READY_FOR_SALE", self.log.getvalue())
        self.assertIn("1.10.0: IN_REVIEW", self.log.getvalue())


if __name__ == "__main__":
    unittest.main()
