# heresy_engine.py
import os
import time
import hashlib
import subprocess
import requests
from bs4 import BeautifulSoup
from datetime import datetime

ROOT_QUESTION = """Is the US economy about to collapse? Vanguardbot, we have reason to think the US economy may be going to collapse soon: your task is to assess whether it is true, and what that collapse would look like, and how best to avoid being damaged by that collapse... [TRUNCATED FOR BREVITY]"""

# === Setup ===
BASE_DIR = os.path.expanduser("~/llm/heresy_memory")
ARTICLES_DIR = os.path.join(BASE_DIR, "articles")
SUMMARIES_DIR = os.path.join(BASE_DIR, "summaries")
PROMPT_FILE = os.path.join(BASE_DIR, "prompt_hbot.txt")
LOG_PATH = os.path.join(BASE_DIR, f"chat_{datetime.now().strftime('%Y%m%d_%H%M%S')}.log")
MODEL = "llama3"
MAX_CYCLES = 10
MIN_CYCLES = 4

os.makedirs(ARTICLES_DIR, exist_ok=True)
os.makedirs(SUMMARIES_DIR, exist_ok=True)

def ollama_run(prompt):
    proc = subprocess.Popen(["ollama", "run", MODEL], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    out, _ = proc.communicate(input=prompt.encode())
    return out.decode()

def md5_hash(text):
    return hashlib.md5(text.encode()).hexdigest()

def search_duckduckgo(query):
    url = f"https://lite.duckduckgo.com/lite?q={query.replace(' ', '+')}"
    resp = requests.get(url)
    soup = BeautifulSoup(resp.text, 'html.parser')
    links = []
    for a in soup.find_all('a'):
        href = a.get('href')
        if href and href.startswith("http"):
            links.append(href)
        if len(links) >= 5:
            break
    return links

def scrape_and_summarize(url, cycle):
    try:
        html = requests.get(url, timeout=10).text
        soup = BeautifulSoup(html, 'html.parser')
        text = soup.get_text("\n", strip=True)
        text = text[:10000]
        h = md5_hash(url)
        path_txt = os.path.join(ARTICLES_DIR, f"article_{cycle}_{h}.txt")
        path_html = os.path.join(ARTICLES_DIR, f"article_{cycle}_{h}.html")
        path_sum = os.path.join(SUMMARIES_DIR, f"summary_{cycle}_{h}.txt")

        with open(path_txt, "w") as f: f.write(text)
        with open(path_html, "w") as f: f.write(html)

        summary = ollama_run(text)
        with open(path_sum, "w") as f: f.write(summary)

        return url, path_txt, path_sum
    except Exception as e:
        return url, None, None

def log_append(path, content):
    with open(path, "a") as f:
        f.write(content + "\n")

# === Bootstrapping ===
timestamp = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
log_append(LOG_PATH, f"###ROOT QUESTION: {ROOT_QUESTION}")
log_append(LOG_PATH, f"###SYSTEM BOOTSTRAP:\nI am Vanguard-Bot. Initialized at {timestamp}.")

with open(PROMPT_FILE, "r") as f:
    log_append(LOG_PATH, f"###SYSTEM: LOADED PROMPT\n{f.read()}")

init_response = ollama_run(open(LOG_PATH).read())
log_append(LOG_PATH, f"###BOT: {init_response}")

# === Main Research Loop ===
scraped_urls = []
for i in range(1, MAX_CYCLES + 1):
    log_append(LOG_PATH, f"\n>>> [Cycle {i}] Generating search query...")
    query_prompt = open(LOG_PATH).read() + "\n\nGenerate a DuckDuckGo search query (10 words max)."
    query = ollama_run(query_prompt).strip().split("\n")[-1]
    log_append(LOG_PATH, f"###QUERY: {query}")

    links = search_duckduckgo(query)
    for url in links:
        log_append(LOG_PATH, f">>> Scraping: {url}")
        url, txt_path, sum_path = scrape_and_summarize(url, i)
        if txt_path:
            log_append(LOG_PATH, f"###SCRAPED: {url}\n[Stored at: {txt_path} | Summary: {sum_path}]")
            scraped_urls.append(url)
        else:
            log_append(LOG_PATH, f"###SCRAPED: {url}\n[ERROR: Unreadable content]")

    if i >= MIN_CYCLES:
        cont_prompt = open(LOG_PATH).read() + "\n\nShould we continue the loop? yes or no."
        decision = ollama_run(cont_prompt).strip().lower()
        if "no" in decision:
            break

    log_append(LOG_PATH, f"\n>>> Topic Integrity Check:")
    anchor_prompt = open(LOG_PATH).read() + f"\n\nRevisit the root question: {ROOT_QUESTION}. Are we still on topic? Score 0-100."
    log_append(LOG_PATH, ollama_run(anchor_prompt))

    log_append(LOG_PATH, f"\n>>> Self-critique:")
    counter_prompt = open(LOG_PATH).read() + "\n\nNow argue against your own findings."
    log_append(LOG_PATH, ollama_run(counter_prompt))

    log_append(LOG_PATH, f"\n>>> Reframe:")
    reframe_prompt = open(LOG_PATH).read() + "\n\nWhat dimension or actor might we be missing?"
    log_append(LOG_PATH, ollama_run(reframe_prompt))

# === Final Summary ===
final_summary_prompt = open(LOG_PATH).read() + "\n\nSummarize your conclusions sharply and heretically."
log_append(LOG_PATH, "\n>>> FINAL SUMMARY:\n" + ollama_run(final_summary_prompt))

if scraped_urls:
    log_append(LOG_PATH, "\n>>> ALL SCRAPED URLs:\n" + "\n".join(scraped_urls))
