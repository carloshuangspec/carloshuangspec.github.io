"""Send one Framepick brief with a user-owned WeChat official account. Dry run by default."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys
from urllib.parse import urlencode
from urllib.request import HTTPRedirectHandler, Request, build_opener

BASE = "https://api.weixin.qq.com/cgi-bin/"
LIMITS = {"title": 40, "body": 180, "note": 40}


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def fields(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or data.keys() != LIMITS.keys():
        raise ValueError
    for name, limit in LIMITS.items():
        value = data[name]
        if not isinstance(value, str) or not value.strip() or len(value) > limit:
            raise ValueError
    return {name: {"value": data[name].strip()} for name in LIMITS}


def post(route, payload):
    req = Request(BASE + route, data=json.dumps(payload, ensure_ascii=False).encode(),
                  headers={"Content-Type": "application/json"})
    with build_opener(NoRedirect()).open(req, timeout=15) as response:
        result = json.load(response)
    if not isinstance(result, dict):
        raise ValueError
    return result


def send(data, state):
    settings = {}
    for name in ("APP_ID", "APP_SECRET", "TEMPLATE_ID", "OPENID"):
        value = os.environ.get("WECHAT_" + name, "").strip()
        if not value:
            raise SystemExit("缺少环境变量 WECHAT_" + name)
        settings[name] = value

    payload = {"touser": settings["OPENID"], "template_id": settings["TEMPLATE_ID"], "data": data}
    identity = json.dumps([settings["APP_ID"], payload], sort_keys=True).encode()
    state.mkdir(parents=True, mode=0o700, exist_ok=True)
    receipt = state / (hashlib.sha256(identity).hexdigest() + ".status")
    if receipt.exists():
        raise SystemExit("已有相同消息的提交记录，请先人工核对。")
    try:
        result = post("stable_token", {"grant_type": "client_credential",
                                       "appid": settings["APP_ID"], "secret": settings["APP_SECRET"]})
        token = result.get("access_token")
        if not isinstance(token, str) or not token:
            raise ValueError
    except (ValueError, OSError):
        raise SystemExit("无法获取微信授权，未提交消息。请核对应用配置、IP 白名单和网络。") from None

    try:
        with receipt.open("x", encoding="ascii") as claim:
            claim.write("pending\n")
            claim.flush()
            os.fsync(claim.fileno())
    except FileExistsError:
        raise SystemExit("另一任务已领取这条消息。") from None
    try:
        result = post("message/template/send?" + urlencode({"access_token": token}), payload)
        code = result.get("errcode")
        if type(code) is not int:
            raise ValueError
    except (ValueError, OSError):
        raise SystemExit("提交结果未知，记录保留。请人工核对，勿自动重发。") from None
    if code:
        receipt.write_text(f"rejected {code}\n", encoding="ascii")
        raise SystemExit(f"微信拒绝，错误码 {code}。记录已保留。")
    receipt.write_text("accepted\n", encoding="ascii")
    print("微信接口已受理，请在收件设备核验。")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--send", action="store_true", help="使用本机环境变量向一个 OpenID 真实发送")
    parser.add_argument("--state-dir", type=Path, default=Path.home() / ".framepick" / "briefs")
    args = parser.parse_args()
    try:
        data = fields(args.file)
    except (ValueError, OSError):
        raise SystemExit("无法读取简报，请检查 title、body、note 字段及长度。") from None
    if not args.send:
        print("简报字段校验通过。离线预检完成，未读取微信凭据，未发送。")
        return
    try:
        send(data, args.state_dir)
    except OSError:
        sys.exit("无法保存本机状态，请核对记录和收件设备，勿自动重试。")


if __name__ == "__main__":
    main()
