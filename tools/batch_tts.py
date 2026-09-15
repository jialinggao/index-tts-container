# -*- coding: utf-8 -*-
"""
IndexTTS2 批量合成脚本（调用本机 Gradio WebUI API）

用法示例（先不要执行，等当前任务跑完再运行）:
    python batch_tts.py --prompt path/to/sample.wav --text segments.txt --out outputs_dir

segments.txt 格式：每行一段（空行自动跳过），按行顺序生成 0001.wav / 0002.wav / ...
支持断点续跑：输出目录中已存在的编号文件会自动跳过。
"""

import argparse
import json
import shutil
import sys
import time
from pathlib import Path

import requests

BASE = "http://localhost:7860"
# gen_single 的 26 个参数按顺序取默认值（来自 /gradio_api/info，IndexTTS-2.5）
EMO_METHOD_DEFAULT = "Same as the voice reference"


def upload_prompt(audio_path: Path) -> str:
    """上传参考音频，返回服务端路径"""
    with open(audio_path, "rb") as f:
        resp = requests.post(
            f"{BASE}/gradio_api/upload",
            files={"files": (audio_path.name, f)},
            timeout=120,
        )
    resp.raise_for_status()
    return resp.json()[0]


def call_gen_single(prompt_server_path: str, text: str) -> dict:
    """提交合成请求，返回 event_id"""
    data = [
        EMO_METHOD_DEFAULT,                                    # emo_control_method
        {"path": prompt_server_path, "meta": {"_type": "gradio.FileData"}},  # prompt
        text,                                                  # text
        "ZH",                                                  # lang_choice（2.5 新增）
        None,                                                  # emo_ref_path
        0.65,                                                  # emo_weight
        0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,                # vec1-vec8
        "",                                                    # emo_text
        False,                                                 # emo_random
        120,                                                   # max_text_tokens_per_segment
        1.0,                                                   # duration_factor（2.5 新增，语速）
        True,                                                  # do_sample
        0.8,                                                   # top_p
        30,                                                    # top_k
        0.8,                                                   # temperature
        0.0,                                                   # length_penalty
        3,                                                     # num_beams
        10.0,                                                  # repetition_penalty
        1500,                                                  # max_mel_tokens
    ]
    resp = requests.post(
        f"{BASE}/gradio_api/call/gen_single",
        json={"data": data},
        timeout=60,
    )
    resp.raise_for_status()
    return resp.json()["event_id"]


def wait_result(event_id: str, timeout: float = 1800) -> dict:
    """轮询 SSE 流直到 complete/error，返回结果 FileData"""
    with requests.get(
        f"{BASE}/gradio_api/call/gen_single/{event_id}",
        stream=True,
        timeout=timeout,
    ) as resp:
        resp.raise_for_status()
        event = None
        for line in resp.iter_lines(decode_unicode=True):
            if line is None:
                continue
            if line.startswith("event:"):
                event = line.split(":", 1)[1].strip()
            elif line.startswith("data:") and event == "complete":
                data = json.loads(line.split(":", 1)[1])
                # 2.0 返回单个 FileData；2.5 返回输出列表，元素可能包一层
                # {"value": FileData, "__type__": "update"}，取第一个音频结果
                if isinstance(data, dict):
                    return data.get("value", data)
                if isinstance(data, list):
                    for item in data:
                        if not isinstance(item, dict):
                            continue
                        fd = item.get("value", item)
                        if isinstance(fd, dict) and (fd.get("path") or fd.get("url")):
                            return fd
                raise RuntimeError(f"complete 数据结构未识别: {json.dumps(data, ensure_ascii=False)[:500]}")
            elif line.startswith("data:") and event == "error":
                raise RuntimeError("服务端返回 error（可能显存不足或输入非法）")
    raise RuntimeError("SSE 流结束但未收到结果")


def download_audio(file_data: dict, dest: Path):
    url = file_data.get("url") or f"/gradio_api/file={file_data['path']}"
    if not url.startswith("http"):
        url = f"{BASE}{url}"  # 相对路径才需要拼接 BASE
    with requests.get(url, stream=True, timeout=300) as resp:
        resp.raise_for_status()
        with open(dest, "wb") as f:
            shutil.copyfileobj(resp.raw, f)


def main():
    global BASE
    parser = argparse.ArgumentParser(description="IndexTTS2 批量合成")
    parser.add_argument("--prompt", required=True, help="参考样例音频路径")
    parser.add_argument("--text", required=True, help="分段文本文件（每行一段）")
    parser.add_argument("--out", default="batch_out", help="输出目录")
    parser.add_argument("--api", default=BASE, help="WebUI 地址")
    args = parser.parse_args()

    BASE = args.api.rstrip("/")

    prompt_path = Path(args.prompt)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    segments = [ln.strip() for ln in Path(args.text).read_text(encoding="utf-8-sig").splitlines() if ln.strip()]
    if not segments:
        print("文本文件为空")
        sys.exit(1)
    print(f"共 {len(segments)} 段，输出目录: {out_dir}")

    print("上传参考音频...")
    server_path = upload_prompt(prompt_path)

    ok, fail = 0, 0
    for idx, text in enumerate(segments, start=1):
        dest = out_dir / f"{idx:04d}.wav"
        if dest.exists():
            print(f"[{idx}/{len(segments)}] 已存在，跳过: {dest.name}")
            ok += 1
            continue

        print(f"[{idx}/{len(segments)}] 合成中: {text[:30]}...")
        try:
            event_id = call_gen_single(server_path, text)
            file_data = wait_result(event_id)
            download_audio(file_data, dest)
            print(f"    完成 -> {dest.name}")
            ok += 1
        except Exception as e:
            print(f"    失败: {e}")
            fail += 1
            time.sleep(5)  # 失败后稍等再继续下一段

    print(f"完成: 成功 {ok} 段, 失败 {fail} 段")
    sys.exit(1 if fail else 0)


if __name__ == "__main__":
    main()
