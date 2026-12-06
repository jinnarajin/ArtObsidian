#!/usr/bin/env bash
# 참가할 이벤트(공모전·해커톤) 크롤러 — 새 글만 디스코드 웹훅으로 전송
# 소스: 캠퍼스픽 IT 공모전, Devpost 해커톤
# 첫 실행은 seen 파일만 채우고 전송 안 함 (폭탄 방지)
set -euo pipefail
cd "$(dirname "$0")/.."

SEEN=.github/event-bot-seen.txt
UA="Mozilla/5.0"
new=()
seed=0
[ -f "$SEEN" ] || { seed=1; touch "$SEEN"; }

add() { # add <id> <표시줄>
  grep -qxF "$1" "$SEEN" && return 0
  echo "$1" >> "$SEEN"
  [ "$seed" = 1 ] || new+=("$2")
}

# --- 캠퍼스픽 IT/소프트웨어/게임 공모전 ---
html=$(curl -sf "https://www.campuspick.com/contest?category=108" -H "User-Agent: $UA")
while IFS=$'\t' read -r id title; do
  [ -n "$id" ] || continue
  title=$(echo "$title" | sed 's/&amp;/\&/g; s/&quot;/"/g; s/&#39;/'"'"'/g')
  add "cp$id" "📌 $title → <https://www.campuspick.com/contest/view?id=$id>"
done < <(echo "$html" \
  | grep -oE '<a href="/contest/view\?id=[0-9]+"><img[^>]*alt="[^"]*"' \
  | sed -E 's|<a href="/contest/view\?id=([0-9]+)"><img[^>]*alt="([^"]*)"|\1\t\2|')

# --- Devpost 해커톤 (공식 API) ---
json=$(curl -sf "https://devpost.com/api/hackathons?per_page=20" -H "User-Agent: $UA")
while IFS=$'\t' read -r id title url dates; do
  add "dp$id" "🌐 $title ($dates) → <$url>"
done < <(echo "$json" | jq -r '.hackathons[] | select(.open_state=="open")
  | [.id, .title, .url, .submission_period_dates] | @tsv')

[ "$seed" = 1 ] && { echo "첫 실행: seen 파일만 생성 ($(wc -l < "$SEEN")건), 전송 안 함"; exit 0; }
[ ${#new[@]} -eq 0 ] && { echo "새 이벤트 없음"; exit 0; }

echo "새 이벤트 ${#new[@]}건"
# ponytail: 한 번에 최대 8건만 전송 (디스코드 2000자 제한), 나머지는 다음 실행 때
printf '%s\n' "${new[@]:0:8}" \
  | jq -Rs '{content: ("🎪 새 이벤트 떴다!\n" + .)}' \
  | curl -sf -H "Content-Type: application/json" -d @- "$EVENT_WEBHOOK"
