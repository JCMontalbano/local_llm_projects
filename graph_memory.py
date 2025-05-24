# graph_memory.py
# -------------------
# This module handles inserting and retrieving memory nodes and edges
# from Homebot's persistent memory graph stored in SQLite.

import sqlite3
import json
import time
from sentence_transformers import SentenceTransformer
from typing import List, Tuple

# Load a pretrained sentence embedding model from Hugging Face
model = SentenceTransformer("all-MiniLM-L6-v2")  # fast, lightweight, solid for memory

# Path to SQLite file that stores the memory graph
DB_PATH = "homebot_memory.db"

# -------------------
# SCHEMA INIT
# -------------------
def init_db():
    """Create tables if they don't exist."""
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()

    # Nodes represent memory chunks
    cur.execute('''
        CREATE TABLE IF NOT EXISTS nodes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            text TEXT NOT NULL,
            embedding TEXT NOT NULL,
            timestamp INTEGER DEFAULT (strftime('%s','now'))
        )
    ''')

    # Edges represent semantic or temporal relationships between nodes
    cur.execute('''
        CREATE TABLE IF NOT EXISTS edges (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            from_id INTEGER,
            to_id INTEGER,
            relation TEXT,
            weight REAL DEFAULT 1.0,
            FOREIGN KEY(from_id) REFERENCES nodes(id),
            FOREIGN KEY(to_id) REFERENCES nodes(id)
        )
    ''')

    conn.commit()
    conn.close()

# -------------------
# INSERTION
# -------------------
def insert_memory(text: str) -> int:
    """
    Inserts a memory node with its embedding into the graph.
    Returns the new node's ID.
    """
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()

    # Embed the text into a high-dimensional vector
    embedding = model.encode(text).tolist()
    embedding_json = json.dumps(embedding)

    # Insert into nodes table
    cur.execute('''
        INSERT INTO nodes (text, embedding) VALUES (?, ?)
    ''', (text, embedding_json))

    node_id = cur.lastrowid
    conn.commit()
    conn.close()
    return node_id

# -------------------
# QUERYING
# -------------------
def cosine_similarity(v1: List[float], v2: List[float]) -> float:
    """Returns cosine similarity between two vectors."""
    import numpy as np
    v1, v2 = np.array(v1), np.array(v2)
    return float(np.dot(v1, v2) / (np.linalg.norm(v1) * np.linalg.norm(v2)))

def search_memory(query: str, top_k: int = 5) -> List[Tuple[str, float]]:
    """
    Given a user query, return the top_k most semantically similar memory texts.
    Returns a list of (text, similarity score) tuples.
    """
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()
    cur.execute("SELECT id, text, embedding FROM nodes")
    rows = cur.fetchall()
    conn.close()

    # Encode the search query
    query_vec = model.encode(query).tolist()
    results = []

    for _, text, emb_json in rows:
        emb_vec = json.loads(emb_json)
        score = cosine_similarity(query_vec, emb_vec)
        results.append((text, score))

    # Sort by similarity and return top_k
    results.sort(key=lambda x: x[1], reverse=True)
    return results[:top_k]

# -------------------
# EXAMPLE USAGE
# -------------------
if __name__ == "__main__":
    init_db()  # Create tables if needed
    print("Initialized DB.")

    # Example: Insert a memory
    memory = "J said he's building robot friends because he's lonely."
    node_id = insert_memory(memory)
    print(f"Inserted memory node {node_id}.")

    # Example: Query memory
    query = "Do I ever talk about feeling alone?"
    hits = search_memory(query)
    print("Top matches:")
    for text, score in hits:
        print(f"\n[{score:.2f}] {text}")
