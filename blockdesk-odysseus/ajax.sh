#!/bin/sh
set -eu
cd /models
if [ ! -w . ]; then
    echo 'Cannot write to /models. Check model directory ownership.' >&2
    sleep 60
    exit 1
fi
base=https://huggingface.co/pewdsiepie/Ajax-9B-GGUF/resolve/9b5d7f1e836ebf8c3d1061264aedfb482ced73ed

fetch_model() {
    file=$1
    digest=$2
    size=$3
    if [ -f "$file" ] && [ "$(stat -c %s "$file")" = "$size" ] &&
        printf '%s  %s\n' "$digest" "$file" | sha256sum -c -; then
        return
    fi
    echo "Downloading $file ($size bytes)"
    part="$file.part"
    if [ -f "$part" ] && [ "$(stat -c %s "$part")" -gt "$size" ]; then
        rm -f -- "$part"
    fi
    if [ ! -f "$part" ] || [ "$(stat -c %s "$part")" != "$size" ]; then
        curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
            --connect-timeout 30 --speed-limit 1024 --speed-time 90 --retry 5 --retry-delay 10 \
            --continue-at - --output "$part" "$base/$file"
    fi
    if ! printf '%s  %s\n' "$digest" "$part" | sha256sum -c -; then
        rm -f -- "$part"
        sleep 30
        exit 1
    fi
    mv -f -- "$part" "$file"
}

fetch_model ajax-base-Q4_K_M.gguf 0484bdb9ce47c5ffc3f2bdee86c1a7a6a91ae3b31a1563baf73d707160b63723 5780098720
fetch_model ajax-adapter-f32.gguf 9829109f27c7cd01a9ab11e3e9a1a4d8ed1b000d776d373aad05aec43428184f 346260896
fetch_model mmproj-ajax-f16.gguf c8cdf77cfff9640da21570a7cd9a520eba6385d38f4fd825a3b1a9c6dde16ec9 918165440

cd /app
echo 'Starting Ajax with 8 CPU threads for generation and prompt processing'
(
    until curl -fs --max-time 4 http://127.0.0.1:8080/health >/dev/null; do sleep 5; done
    echo 'Ajax ready'
    response=$(curl -fsS --max-time 240 -H 'Content-Type: application/json' \
        -d '{"model":"Ajax-9B","messages":[{"role":"user","content":"Count from one to twenty."}],"max_tokens":16,"chat_template_kwargs":{"enable_thinking":false}}' \
        http://127.0.0.1:8080/v1/chat/completions) || response=""
    if printf '%s' "$response" | grep -q '"completion_tokens":[ ]*[1-9]'; then
        echo 'Ajax inference check passed'
        printf '%s' "$response" | grep -oE '"(predicted_per_second|completion_tokens)":[ ]*[0-9.]+' || true
    else
        echo 'Ajax inference check inconclusive' >&2
    fi
) &

exec /app/llama-server -m /models/ajax-base-Q4_K_M.gguf --lora /models/ajax-adapter-f32.gguf \
    --mmproj /models/mmproj-ajax-f16.gguf --alias Ajax-9B --jinja -ngl 0 -t 8 -tb 8 \
    -c 16384 -np 1 -b 256 -ub 128 --temp 1 --top-p 0.95 --host 0.0.0.0 --port 8080
