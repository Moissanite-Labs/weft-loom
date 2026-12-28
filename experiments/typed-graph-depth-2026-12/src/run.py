import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unified_graph_engine.benchmark import main

main(sys.argv[1])
