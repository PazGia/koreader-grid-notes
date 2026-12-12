"""Prueba el generador: cada puzzle debe tener exactamente una solución.
La cuenta de soluciones se hace aparte, en Python, para no confiar en el mismo código."""
import os, sys, time, random
import lupa.lua51 as lupa

PLUGIN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nuncacuatro.koplugin")

def windows(n, diag):
    dirs = [(0, 1), (1, 0)] + ([(1, 1), (1, -1)] if diag else [])
    return [[(r + k*a) * n + c + k*b for k in range(4)]
            for a, b in dirs for r in range(n) for c in range(n)
            if 0 <= r + 3*a < n and 0 <= c + 3*b < n]

def count(g, n, diag):
    of = [[] for _ in g]
    for w in windows(n, diag):
        for i in w: of[i].append(w)
    g = list(g)
    def ok(i):
        return all(len({g[j] for j in w}) > 1 or g[w[0]] == 0 for w in of[i])
    def options(i):
        out = []
        for v in (1, 2):
            g[i] = v
            if ok(i): out.append(v)
        g[i] = 0
        return out
    def go():
        best, opts = None, None
        for i, v in enumerate(g):
            if v == 0:
                o = options(i)
                if len(o) < 2:
                    best, opts = i, o
                    break
                if best is None: best, opts = i, o
        if best is None: return 1
        total = 0
        for v in opts:
            g[best] = v
            total += go()
            g[best] = 0
            if total > 1: break
        return total
    return go()

lua = lupa.LuaRuntime(unpack_returned_tuples=True)
Logic = lua.execute(open(os.path.join(PLUGIN, "nc_logic.lua")).read())
lua.execute("math.randomseed(%d)" % random.randrange(1 << 30))
runs = int(sys.argv[1]) if len(sys.argv) > 1 else 3
bad = 0
for n in (6, 8, 9, 10):
    for diag in (True, False):
        for level in ("basico", "intermedio", "avanzado"):
            empties, worst, probe = [], 0, 0
            for _ in range(runs):
                t = time.time()
                p, s = Logic.generate(n, diag, level)
                worst = max(worst, time.time() - t)
                p = [p[i] for i in range(1, n*n + 1)]
                s = [s[i] for i in range(1, n*n + 1)]
                assert all(a in (0, b) for a, b in zip(p, s))
                assert not any(len({s[i] for i in w}) == 1 for w in windows(n, diag))
                if count(p, n, diag) != 1: bad += 1
                empties.append(p.count(0))
                probe += not Logic.deducible(lua.table_from(p), n, diag, 1)
            print(f"{n}x{n} diag={diag!s:5} {level:10} vacías {min(empties)}-{max(empties)}/{n*n}  "
                  f"peor {worst*1000:.0f} ms  piden deducción larga {probe}/{runs}")
print("puzzles sin solución única:", bad)
sys.exit(1 if bad else 0)
