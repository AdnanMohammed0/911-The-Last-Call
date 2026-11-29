# Opening voice pack

The Station 4 intro, Route 9 Crash and Reservoir Payphone use local English and Iraqi Arabic MP3s. Language is selected per player under Settings → Caller voice. The UI language controls the transcript and subtitles independently.

The private pack goes in `user://opening_voice`. On the standard Windows project this is `%APPDATA%\Godot\app_userdata\911-The-last-call\opening_voice`. Each player installs both languages before the private playtest so the host can time the shared dialogue. The layout is `<language>/<call_id>/<node_id>.mp3`, with `en` and `ar-IQ` as language folders. Intro IDs are `station_intro/shot_1.mp3` through `shot_3.mp3`. Missing dialogue files use the transcript.

1. Run `python tools/generate_opening_voice.py --catalog` to check the batch size.
2. Set `ELEVENLABS_API_KEY` locally. Choose premade or Voice Design voices your account can use via the API. Run the script with `--sample`, `--output` pointing to the voice folder, and the four options `--en-male`, `--en-female`, `--ar-male`, and `--ar-female` set to their respective voice IDs.
3. Listen to the samples with an Iraqi speaker. Replace rejected files and correct their performance before rerunning with `--all`. Keep each station radio line below seven seconds.
4. Distribute the private local pack with ElevenLabs credit for the non-commercial team playtest. Keep the pack and API key out of Git. Any commercial release needs properly licensed replacement recordings.
