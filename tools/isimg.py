import sys
d = open(sys.argv[1], 'rb').read(4)
sys.exit(0 if d[:3] == b'\xff\xd8\xff' or d[:4] == b'\x89PNG' else 1)
