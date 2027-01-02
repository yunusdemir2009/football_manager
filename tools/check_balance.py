# -*- coding: utf-8 -*-
"""game.db denge denetimi: match.dart'in gol formulunun sadelestirilmis (dakikasiz, Poisson) hali.

Kullanim: python check_balance.py ../assets/game.db [kSpread]
"""
import math, random, sqlite3, statistics as st, sys

db = sqlite3.connect(sys.argv[1])
K = float(sys.argv[2]) if len(sys.argv) > 2 else 20.0
squads = {}
for tid, grp, ca in db.execute('SELECT team_id,grp,ca FROM Players'):
    squads.setdefault(tid, {}).setdefault(grp, []).append(ca)


def rating(s):  # 4-4-2 en iyi 11
    top = lambda g, n: st.mean(sorted(s[g], reverse=True)[:n])
    gk, d, m, f = top('GK', 1), top('DEF', 4), top('MID', 4), top('FWD', 2)
    return (2 * f + m) / 3, (2 * d + gk) / 3


def poisson(rng, lam):
    l, k, p = math.exp(-lam), 0, 1.0
    while True:
        p *= rng.random()
        if p <= l:
            return k
        k += 1


rng = random.Random(1)
for lid, name in db.execute('SELECT id,name FROM Leagues WHERE id IN (1,2,8,19,32)').fetchall():
    teams = db.execute('SELECT id,name,budget FROM Teams WHERE league_id=?', (lid,)).fetchall()
    R = {t[0]: rating(squads[t[0]]) for t in teams}
    aa, ad = (st.mean(x[i] for x in R.values()) for i in (0, 1))
    champs, top, bot, goals, n = {}, [], [], 0, 0
    for _ in range(200):
        pts = dict.fromkeys(R, 0)
        for h in R:
            for a in R:
                if h == a:
                    continue
                lh = 1.24 * 1.12 * math.exp(((R[h][0] - aa) - (R[a][1] - ad)) / K)
                la = 1.24 * 0.90 * math.exp(((R[a][0] - aa) - (R[h][1] - ad)) / K)
                x, y = poisson(rng, lh), poisson(rng, la)
                goals += x + y; n += 1
                pts[h] += 3 if x > y else 1 if x == y else 0
                pts[a] += 3 if y > x else 1 if x == y else 0
        c = max(pts, key=pts.get)
        champs[c] = champs.get(c, 0) + 1
        top.append(pts[c]); bot.append(min(pts.values()))
    nm = {t[0]: t[1] for t in teams}
    best = sorted(champs.items(), key=lambda x: -x[1])[:4]
    ov = [sum(v) / 2 for v in R.values()]
    print(f'{name}: guc {min(ov):.1f}-{max(ov):.1f} | gol/mac {goals / n:.2f} | sampiyon puani {st.mean(top):.0f}, sonuncu {st.mean(bot):.0f} | '
          + ', '.join(f'{nm[i]} %{c / 2:.0f}' for i, c in best))
