"""Offline regression tests. Never contact WeChat or load a real account."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import send_brief


class BriefTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.file = self.root / "brief.json"
        self.file.write_text(json.dumps({"title":"Sample", "body":"Test only", "note":"Preview"}))
        self.data = send_brief.fields(self.file)
        self.state = self.root / "state"
        env = patch.dict(os.environ, {f"WECHAT_{k}":"fixture" for k in
                                      ["APP_ID","APP_SECRET","OPENID","TEMPLATE_ID"]}, clear=True)
        env.start()
        self.addCleanup(env.stop)
        api = patch.object(send_brief, "post")
        self.post = api.start()
        self.addCleanup(api.stop)

    def test_preview_no_requests_or_receipts(self):
        with patch("sys.argv", ["send_brief.py",str(self.file)]), patch.dict(os.environ, {}, clear=True):
            send_brief.main()
        self.post.assert_not_called()
        self.assertFalse(self.state.exists())

    def test_invalid_fields(self):
        for bad in [{}, {"title": "a","body": "b","note": " "}, {"title":"x"*41,"body":"b","note":"c"}]:
            self.file.write_text(json.dumps(bad))
            with self.assertRaises(ValueError):
                send_brief.fields(self.file)

    def test_one_delivery(self):
        self.post.side_effect = [{"access_token":"fixture"}, {"errcode":0}]
        send_brief.send(self.data, self.state)
        self.assertEqual(self.post.call_args.args[1]["data"]["body"], {"value":"Test only"})
        with self.assertRaises(SystemExit):
            send_brief.send(self.data, self.state)
        self.assertEqual(self.post.call_count, 2)

    def test_uncertain_or_rejected_does_not_retry(self):
        for i, result in enumerate([TimeoutError(), {}, {"errcode":40003}]):
            self.post.reset_mock()
            self.post.side_effect = [{"access_token":"fixture"}, result]
            for _ in range(2):
                with self.assertRaises(SystemExit):
                    send_brief.send(self.data, self.state / str(i))
            self.assertEqual(self.post.call_count, 2)

    def test_authorization_failure_does_not_consume_claim(self):
        self.post.return_value = {"errcode":40013}
        with self.assertRaises(SystemExit):
            send_brief.send(self.data, self.state)
        self.assertFalse(list(self.state.iterdir()))


if __name__ == "__main__":
    unittest.main()
