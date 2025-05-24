#!/usr/bin/expect -f

set timestamp [exec date +%Y%m%d_%H%M%S]
set now_human [exec date "+%B %d, %Y at %I:%M %p"]
set memory_dir "$env(HOME)/llm/homebot_memory"
set logfile "$memory_dir/homebot_session_$timestamp.log"
set prompt_file "/tmp/homebot_prompt.txt"

file mkdir $memory_dir

# Get last session memory
set last_session ""
catch { set last_session [exec ls -1t "$memory_dir"/homebot_session_*.log] }

if {[string length $last_session] > 0} {
    set memory_tail [exec tail -n 20 [lindex $last_session 0]]
} else {
    set memory_tail "(no memory found; this may be your first session)"
}

# Build prompt
set seed_prompt "You are Homebot. I am J. You were summoned on $now_human.\n\
If I refer to someone named N, that is my son. If you are unsure who is speaking, ask.\n\
If you forgot our previous conversation, here are your last words:\n\n\
$memory_tail\n\n\
Now respond in character as Homebot."

# Write to prompt file and display it
set fh [open $prompt_file "w"]
puts $fh $seed_prompt
close $fh

puts "\n--- Injected Prompt ---\n"
puts "$seed_prompt\n"

# Start interactive session
log_file -a $logfile
spawn ollama run llama3

expect ">>>"
send -- "$seed_prompt\r"

interact

