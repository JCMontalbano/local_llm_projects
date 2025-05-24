#!/bin/bash

# === Configuration ===
TIMESTAMP="$(date '+%Y-%m-%d %H:%M:%S')"              # Capture current timestamp for reference
HERESY_NAME="heresy-bot"                                # Name identifier for Heresy-Bot
MODEL="llama3"                                          # Model to use with Ollama
SEED_PROMPT_FILE="$HOME/llm/heresy_memory/prompt_hbot.txt"  # File containing seed prompt text
CHAT_LOG="$HOME/llm/heresy_memory/chat_$(date +%Y%m%d_%H%M%S).log"  # Timestamped log path
MAX_CYCLES=10                                             # Max number of recursive research cycles
MIN_CYCLES=4                                              # Minimum number of required research cycles
SEARCH_ENGINE_URL="https://lite.duckduckgo.com/lite?q="  # DuckDuckGo lite search endpoint
ROOT_QUESTION="Is Elon Musk being targeted by a coordinated, astroturfed propaganda campaign due to Twitter acquisition and defunding of USAID?"

# Ensure memory directory exists
mkdir -p "$(dirname "$CHAT_LOG")"

# === Simplifier Function for Query Sanitization ===
simplify_query() {
  echo "$1" | sed 's/["()]//g' | tr -s ' ' | cut -c1-120
}

# === Step 1: Initial Chat Session ===
echo ">>> Starting Heresy-Bot interactive chat session..."
echo ">>> Timestamp: $TIMESTAMP" | tee -a "$CHAT_LOG"
echo ">>> Session log: $CHAT_LOG"
echo "###ROOT QUESTION: $ROOT_QUESTION" >> "$CHAT_LOG"

# Inject timestamp into prompt for initialization memory
INIT_PROMPT="###SYSTEM BOOTSTRAP:\nI am Vanguard-Bot. I was initialized on $TIMESTAMP. This timestamp is embedded into my conscious context.\nI am an autonomous cognition unit tasked with breaking epistemological orthodoxy. I must retain this timestamp for temporal grounding."
echo -e "$INIT_PROMPT" >> "$CHAT_LOG"

# Append seed prompt content
{
  echo "###SYSTEM: LOADED PROMPT FROM $SEED_PROMPT_FILE"
  cat "$SEED_PROMPT_FILE"
} >> "$CHAT_LOG"

# Run model with full system + seed prompt and capture first response
FIRST_RESPONSE=$(cat "$CHAT_LOG" | ollama run $MODEL)
echo "###BOT: $FIRST_RESPONSE" | tee -a "$CHAT_LOG"

echo -e "\n>>> Begin interactive session. Type /bye when ready to begin research phase." | tee -a "$CHAT_LOG"

# Manual interactive loop
while true; do
    read -rp ">>> You: " INPUT
    echo "###USER: $INPUT" >> "$CHAT_LOG"
    if [[ "$INPUT" == "/bye" ]]; then
        echo ">>> Ending interactive session..." | tee -a "$CHAT_LOG"
        break
    fi
    FULL_CONTEXT=$(cat "$CHAT_LOG")
    RESPONSE=$(echo -e "$FULL_CONTEXT\n\nUser: $INPUT" | ollama run $MODEL)
    echo "###BOT: $RESPONSE" | tee -a "$CHAT_LOG"
done

# === Step 2: Begin Recursive Research Loop ===
SCRAPED_LOG=()

for (( i=1; i<=$MAX_CYCLES; i++ )); do
    echo -e "\n>>> [Cycle $i] Generating search query..." | tee -a "$CHAT_LOG"

    QUERY=$(echo -e "$(cat \"$CHAT_LOG\")\n\nVanguard-Bot, write a DuckDuckGo search query to deepen our investigation. Only output the query, no explanation. Use fewer than 10 words." | ollama run $MODEL | tail -n 10 | grep -v ">>>")
    echo "###QUERY: $QUERY" | tee -a "$CHAT_LOG"

    if [[ -z "$QUERY" ]]; then
        echo ">>> No query generated, breaking." | tee -a "$CHAT_LOG"
        break
    fi

    CLEAN_QUERY=$(simplify_query "$QUERY")
    echo ">>> Fetching search results for: $CLEAN_QUERY"
    RESULTS=$(curl -sG "${SEARCH_ENGINE_URL}$(echo "$CLEAN_QUERY" | sed 's/ /+/g')" | html2text -width 100 | head -n 40)
    echo -e "###RESULTS:\n$RESULTS" >> "$CHAT_LOG"

    CHOSEN=$(echo -e "$(cat \"$CHAT_LOG\")\n\nSelect the most useful URLs (max 5) from above. Return them one per line." | ollama run $MODEL | tail -n 10)
    echo "###CHOSEN LINKS:" >> "$CHAT_LOG"
    echo "$CHOSEN" | tee -a "$CHAT_LOG"

    while read -r URL; do
        if [[ "$URL" =~ ^http ]]; then
            echo ">>> Scraping: $URL"
            PAGE=$(curl -sL "$URL" | html2text -width 100 | head -c 10000)
            echo -e "###SCRAPED: $URL\n$PAGE" >> "$CHAT_LOG"
            SCRAPED_LOG+=("$URL")
        fi
    done <<< "$CHOSEN"

    CONT=$(echo -e "$(cat \"$CHAT_LOG\")\n\nShould we continue the loop? Answer ONLY yes or no. Respond ONLY yes or no on a line by itself." | ollama run $MODEL | grep -i -m1 -E "^yes$|^no$")
    echo ">>> Bot decision to continue: $CONT"

    if [[ "$CONT" =~ ^[Nn]o$ && $i -ge $MIN_CYCLES ]]; then
        echo ">>> Minimum cycles reached and bot chose to stop." | tee -a "$CHAT_LOG"
        break
    elif [[ "$CONT" =~ ^[Nn]o$ ]]; then
        echo ">>> Bot attempted early exit, but minimum cycles not yet reached. Continuing..." | tee -a "$CHAT_LOG"
    fi

    echo -e "\n>>> Topic Integrity Check:" | tee -a "$CHAT_LOG"
    ANCHOR_CHECK=$(echo -e "$(cat \"$CHAT_LOG\")\n\nRevisit the original question: \"$ROOT_QUESTION\". Is our current investigation still relevant to this root question? If not, course correct. Return a relevance score (0-100) and justification." | ollama run $MODEL)
    echo "###ANCHOR CHECK: $ANCHOR_CHECK" >> "$CHAT_LOG"

    echo -e "\n>>> Self-critique: seeking counterpoints..." | tee -a "$CHAT_LOG"
    COUNTER=$(echo -e "$(cat \"$CHAT_LOG\")\n\nNow argue against your own conclusions. Seek strong counter-evidence and try to disprove yourself." | ollama run $MODEL)
    echo "###COUNTERPOINTS:" >> "$CHAT_LOG"
    echo "$COUNTER" | tee -a "$CHAT_LOG"

    echo -e "\n>>> Reframe: What dimension might be missing?" | tee -a "$CHAT_LOG"
    MISSING=$(echo -e "$(cat \"$CHAT_LOG\")\n\nWhat important dimension or actor might be missing from this investigation? Suggest new lines of inquiry." | ollama run $MODEL)
    echo "###MISSING: $MISSING" >> "$CHAT_LOG"

    NOW_TS=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "\n>>> Cycle Summary at $NOW_TS:" | tee -a "$CHAT_LOG"
    SUMMARY_CYCLE=$(echo -e "$(cat \"$CHAT_LOG\")\n\nSummarize what you've learned so far, discard low-value detours, and focus on what needs deeper inquiry next." | ollama run $MODEL)
    echo "###CYCLE SUMMARY: $SUMMARY_CYCLE" >> "$CHAT_LOG"
done

# === Step 3: Final Summary ===
echo -e "\n>>> Summarizing Heresy-Bot research..." | tee -a "$CHAT_LOG"
SUMMARY=$(echo -e "$(cat \"$CHAT_LOG\")\n\nSummarize the conclusions of your research. Keep it sharp and heretical." | ollama run $MODEL)
echo "$SUMMARY" | tee -a "$CHAT_LOG"

if [[ ${#SCRAPED_LOG[@]} -gt 0 ]]; then
  echo -e "\n>>> All scraped URLs during session:" | tee -a "$CHAT_LOG"
  printf '%s\n' "${SCRAPED_LOG[@]}" | tee -a "$CHAT_LOG"
fi
