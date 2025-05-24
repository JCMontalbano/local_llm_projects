#!/bin/bash

# === Configuration ===
TIMESTAMP="$(date '+%Y-%m-%d %H:%M:%S')"              # Capture current timestamp for reference
HERESY_NAME="heresy-bot"                                # Name identifier for Heresy-Bot
MODEL="llama3"                                          # Model to use with Ollama
SEED_PROMPT_FILE="$HOME/llm/heresy_memory/prompt_hbot.txt"  # File containing seed prompt text
CHAT_LOG="$HOME/llm/heresy_memory/chat_$(date +%Y%m%d_%H%M%S).log"  # Timestamped log path
ARTICLES_DIR="$HOME/llm/heresy_memory/articles"
MAX_CYCLES=10                                             # Max number of recursive research cycles
MIN_CYCLES=4                                              # Minimum number of required research cycles
SEARCH_ENGINE_URL="https://lite.duckduckgo.com/lite?q="  # DuckDuckGo lite search endpoint
ROOT_QUESTION="Is the US economy about to collapse? Vanguardbot, we have reason to think the US economy may be going to collapse soon: your task is to assess whether it is true, and what that collapse would look like, and how best to avoid being damaged by that collapse. The US federal government is over $35 trillion in debt, the USD appears to be inflating. Donald Trump is president (he won the 2024 election, and it is May 24, 2025) and he has enacted controversial tariffs with many countries, and enacted them chaotically, somewhat arbitrarily. Elon Musk took over as head of a new government agency, Department of Government Efficiency or \"DOGE\", and made extensive cuts to federal payrolls. So the US economy is embarking on a risky period of experimentation with growth or isolation. It seems like a major goal is to bring back manufacturing jobs to the USA, and there is some evidence of some success so far. Assess whether the US economy is going to collapse. Do not assess from the perspective of the US as an abstraction: 'Diversifying assets' doesn't help me much as I am not a hedge fund manager with millions of dollars. I am American middle class with a promising tech career and higher than normal aptitude with AI, machine learning, data engineering generally, so I can skill my way out of economic collapse, but not invest my way out. It is also important to note that I am a parent to a young person who is very smart and going to medical school in about 8 years, so we need to also stay close to culture and education. So that's the scenario: 'economic collapse' means a smart tech engineer and his smart kid lose their future inside the collapsing US economy. Frankly, by many people's standards the US economy has already collapsed. Homelessness is very high in the USA right now and credit defaults are rising; meanwhile the interest rates on loans are the highest in 20 years (7.5%) and housing prices are fully out of reach for most people. The situation seems pretty dire economically, but, it might change if the new administration's direction works. Your task is to do research and come to deeply understand whether it will. Got it?"

# Ensure memory directories exist
mkdir -p "$(dirname "$CHAT_LOG")"
mkdir -p "$ARTICLES_DIR"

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

    QUERY=$(echo -e "$(cat "$CHAT_LOG")\n\nVanguard-Bot, write a DuckDuckGo search query to deepen our investigation. Only output the query, no explanation. Use fewer than 10 words." | ollama run $MODEL | tail -n 10 | grep -v ">>>")
    echo "###QUERY: $QUERY" | tee -a "$CHAT_LOG"

    if [[ -z "$QUERY" ]]; then
        echo ">>> No query generated, breaking." | tee -a "$CHAT_LOG"
        break
    fi

    CLEAN_QUERY=$(simplify_query "$QUERY")
    echo ">>> Fetching search results for: $CLEAN_QUERY"
    RESULTS=$(curl -sG "${SEARCH_ENGINE_URL}$(echo "$CLEAN_QUERY" | sed 's/ /+/g')" | html2text -width 100 | head -n 40)
    echo -e "###RESULTS:\n$RESULTS" >> "$CHAT_LOG"

    CHOSEN=$(echo -e "$(cat "$CHAT_LOG")\n\nSelect the most useful URLs (max 5) from above. Return them one per line." | ollama run $MODEL | tail -n 10)
    echo "###CHOSEN LINKS:" >> "$CHAT_LOG"
    echo "$CHOSEN" | tee -a "$CHAT_LOG"

    while read -r URL; do
        if [[ "$URL" =~ ^http ]]; then
            echo ">>> Scraping: $URL"
            RAW_HTML=$(curl -sL "$URL")
            PAGE=$(echo "$RAW_HTML" | html2text -width 100 | head -c 10000)
            SAFE_NAME=$(echo "$URL" | sed 's/[^a-zA-Z0-9]/_/g')
            OUTFILE_TXT="$ARTICLES_DIR/article_${i}_$(date +%s)_$SAFE_NAME.txt"
            OUTFILE_HTML="$ARTICLES_DIR/article_${i}_$(date +%s)_$SAFE_NAME.html"

            if [[ -z "$PAGE" || "$PAGE" =~ ^\s*$ ]]; then
                echo -e "###SCRAPED: $URL\n[ERROR: No content could be extracted from this URL.]" >> "$CHAT_LOG"
            else
                echo "$PAGE" > "$OUTFILE_TXT"
                echo "$RAW_HTML" > "$OUTFILE_HTML"
                echo -e "###SCRAPED: $URL\n[Stored at: $OUTFILE_TXT]" >> "$CHAT_LOG"
                SCRAPED_LOG+=("$URL")
            fi
        fi
    done <<< "$CHOSEN"

    CONT=$(echo -e "$(cat "$CHAT_LOG")\n\nShould we continue the loop? Answer ONLY yes or no. Respond ONLY yes or no on a line by itself." | ollama run $MODEL | grep -i -m1 -E "^yes$|^no$")
    echo ">>> Bot decision to continue: $CONT"

    if [[ "$CONT" =~ ^[Nn]o$ && $i -ge $MIN_CYCLES ]]; then
        echo ">>> Minimum cycles reached and bot chose to stop." | tee -a "$CHAT_LOG"
        break
    elif [[ "$CONT" =~ ^[Nn]o$ ]]; then
        echo ">>> Bot attempted early exit, but minimum cycles not yet reached. Continuing..." | tee -a "$CHAT_LOG"
    fi

    echo -e "\n>>> Topic Integrity Check:" | tee -a "$CHAT_LOG"
    ANCHOR_CHECK=$(echo -e "$(cat "$CHAT_LOG")\n\nRevisit the original question: \"$ROOT_QUESTION\". Is our current investigation still relevant to this root question? If not, course correct. Return a relevance score (0-100) and justification." | ollama run $MODEL)
    echo "###ANCHOR CHECK: $ANCHOR_CHECK" >> "$CHAT_LOG"

    echo -e "\n>>> Self-critique: seeking counterpoints..." | tee -a "$CHAT_LOG"
    COUNTER=$(echo -e "$(cat "$CHAT_LOG")\n\nNow argue against your own conclusions. Seek strong counter-evidence and try to disprove yourself." | ollama run $MODEL)
    echo "###COUNTERPOINTS:" >> "$CHAT_LOG"
    echo "$COUNTER" | tee -a "$CHAT_LOG"

    echo -e "\n>>> Reframe: What dimension might be missing?" | tee -a "$CHAT_LOG"
    MISSING=$(echo -e "$(cat "$CHAT_LOG")\n\nWhat important dimension or actor might be missing from this investigation? Suggest new lines of inquiry." | ollama run $MODEL)
    echo "###MISSING: $MISSING" >> "$CHAT_LOG"

    NOW_TS=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "\n>>> Cycle Summary at $NOW_TS:" | tee -a "$CHAT_LOG"
    SUMMARY_CYCLE=$(echo -e "$(cat "$CHAT_LOG")\n\nSummarize what you've learned so far, discard low-value detours, and focus on what needs deeper inquiry next. Include the current timestamp: $NOW_TS." | ollama run $MODEL)
    echo "###CYCLE SUMMARY: $SUMMARY_CYCLE" >> "$CHAT_LOG"
done

# === Step 3: Final Summary ===
echo -e "\n>>> Summarizing Heresy-Bot research..." | tee -a "$CHAT_LOG"
SUMMARY=$(echo -e "$(cat "$CHAT_LOG")\n\nSummarize the conclusions of your research. Keep it sharp and heretical." | ollama run $MODEL)
echo "$SUMMARY" | tee -a "$CHAT_LOG"

if [[ ${#SCRAPED_LOG[@]} -gt 0 ]]; then
  echo -e "\n>>> All scraped URLs during session:" | tee -a "$CHAT_LOG"
  printf '%s\n' "${SCRAPED_LOG[@]}" | tee -a "$CHAT_LOG"
fi
