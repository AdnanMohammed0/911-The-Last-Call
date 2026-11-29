"""Build the private opening voice pack with the team's ElevenLabs account."""

import argparse
import csv
import json
import os
from pathlib import Path
import re
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import Request, urlopen


PROJECT = Path(__file__).resolve().parents[1]
CALLS = ("call_highway_crash", "call_drowned_voice")
INTRO = "station_intro"
LANGUAGES = ("en", "ar-IQ")


def script_lines():
    intro = (PROJECT / "scenes/dispatch/opening_intro.gd").read_text(encoding="utf-8")
    captions = intro.split("const CAPTIONS: Array[String] = [", 1)[1].split("]", 1)[0]
    for index, line in enumerate(re.findall(r'^\s*(".*"),$', captions, re.MULTILINE), 1):
        voice = "female" if index == 2 else "male"
        yield INTRO, f"shot_{index}", json.loads(line), voice
    for call_id in CALLS:
        graph = (PROJECT / f"data/calls/shift1/{call_id}.tres").read_text(encoding="utf-8")
        for block in re.split(r"(?=^\[sub_resource )", graph, flags=re.MULTILINE):
            node_id = re.search(r'^id = &"([^"]+)"$', block, re.MULTILINE)
            line = re.search(r'^line = (".*")$', block, re.MULTILINE)
            if not node_id or not line or re.search(r'^speaker = ', block, re.MULTILINE):
                continue
            yield call_id, node_id[1], json.loads(line[1]), "male" if call_id == CALLS[0] else "female"


def spoken_text(line):
    return re.sub(r"\([^()]*\)", "", line).strip()


def jobs(sample_only):
    with (PROJECT / "data/localization/ui_ar.loc").open(encoding="utf-8-sig", newline="") as stream:
        arabic = {row[0]: row[1] for row in csv.reader(stream) if len(row) >= 2}
    for call_id, node_id, line, voice in script_lines():
        if sample_only and node_id != "start":
            continue
        for language in LANGUAGES:
            text = spoken_text(line if language == "en" else arabic[line])
            if text and any(character.isalpha() for character in text):
                yield language, call_id, node_id, voice, text


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group(required=True)
    modes.add_argument("--catalog", action="store_true", help="Show line count and character totals without calling the API.")
    modes.add_argument("--sample", action="store_true", help="Generate the first caller line in both languages.")
    modes.add_argument("--all", action="store_true", help="Generate every spoken line, reusing existing MP3 files.")
    parser.add_argument("--output", type=Path, help="Godot user://opening_voice directory.")
    for locale in ("en", "ar"):
        for voice in ("male", "female"):
            parser.add_argument(f"--{locale}-{voice}", metavar="VOICE_ID")
    args = parser.parse_args()
    lines = list(jobs(args.sample))
    if args.catalog:
        for language in LANGUAGES:
            texts = [entry[-1] for entry in lines if entry[0] == language]
            print(f"{language}: {len(texts)} clips / {sum(map(len, texts))} characters")
        return

    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        parser.error("Set ELEVENLABS_API_KEY in your local environment.")
    if args.output is None:
        parser.error("Pass --output with this build's Godot user://opening_voice directory.")
    dest = args.output.resolve()
    if dest == PROJECT or PROJECT in dest.parents:
        parser.error("Use a location outside the repository for private voice assets.")
    if any(not getattr(args, f"{locale}_{voice}") for locale in ("en", "ar") for voice in ("male", "female")):
        parser.error("Provide all four voice IDs. Pick English and Iraqi voices allowed on your account.")
    for language, call_id, node_id, voice, text in lines:
        output = dest / language / call_id / f"{node_id}.mp3"
        if output.exists() and output.stat().st_size > 0:
            continue
        locale = language.split("-")[0]
        voice_id = getattr(args, f"{locale}_{voice}")
        endpoint = f"https://api.elevenlabs.io/v1/text-to-speech/{quote(voice_id, safe='')}"
        request = Request(
            f"{endpoint}?output_format=mp3_44100_128",
            data=json.dumps({"text": text, "model_id": "eleven_v3", "language_code": locale}).encode("utf-8"),
            headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"},
            method="POST",
        )
        try:
            with urlopen(request, timeout=60) as response:
                if response.headers.get_content_type() != "audio/mpeg":
                    raise SystemExit(f"{output.name}: expected MP3 audio")
                audio = response.read()
        except HTTPError as error:
            raise SystemExit(f"{language}/{call_id}/{node_id}: HTTP {error.code}. Re-run after checking account access or credits.") from None
        if not audio:
            raise SystemExit(f"{output.name}: received an empty clip")
        output.parent.mkdir(parents=True, exist_ok=True)
        partial = output.with_suffix(".mp3.part")
        partial.write_bytes(audio)
        partial.replace(output)
        print(f"{language}/{call_id}/{output.name}")


if __name__ == "__main__":
    main()
