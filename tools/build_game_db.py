# -*- coding: utf-8 -*-
"""Mevcut oyuncu havuzunu (Small_Database.db) liglerdeki takimlara dagitip oyun veritabani uretir.

Kullanim:
  python build_game_db.py --src Small_Database.db --out ../assets/game.db [--seed 42]

Sonradan isim degistirmek icin: game.db icindeki Teams.name / Players.name sutunlarini duzenlemek yeterli.
Yeni lig eklemek icin leagues.csv'ye satir ekleyip betigi tekrar calistirin.
"""
import argparse, csv, math, os, random, sqlite3

SQUAD = {'GK': 3, 'DEF': 8, 'MID': 8, 'FWD': 6}   # takim basi 25 oyuncu
HERE = os.path.dirname(os.path.abspath(__file__))


def pos_group(pos):
    p = (pos or '').strip().upper()
    if p.startswith('GK'):
        return 'GK'
    head = p.replace('/', ' ').split()[0] if p else ''
    if head in ('D', 'WB'):
        return 'DEF'
    if head == 'S':
        return 'FWD'
    return 'MID'  # DM, M, AM


def value_of(ca, age):
    f = 1.3 if age <= 23 else 1.0 if age <= 29 else 0.7 if age <= 32 else 0.4
    return int(round((ca / 100.0) ** 4 * 120_000_000 * f, -4))


# Denge sabitleri (degistirirsen tools/check_balance.py ile dogrula)
ELITE_CA = 66               # bu gucun ustundeki yildizlar en iyi kadrolara dagitilir
LISTED_BUDGET_FACTOR = 0.25  # teams_super_lig.csv tutarlarinin transfer kasasina orani
BUDGET_PER_VALUE = 0.2       # diger liglerde transfer kasasi / kadro degeri


def team_target(strength, r):
    """Takimin hedef oyuncu gucu: lig gucu + lig ici sira (r: 0 en guclu, 1 en zayif)."""
    return 35 + 2.7 * strength + 5 * math.exp(-2.0 * r) - 2


def load_pool(path):
    """Mevki grubuna gore oyuncu havuzu: (ca,name,age,pos,fin,pas,tak,vis,sta,pa,club), gucluden zayifa."""
    src = sqlite3.connect(path)
    pool = {g: [] for g in SQUAD}
    q = "SELECT name,age,position,finishing,passing,tackling,vision,stamina,ca,pa,club FROM Players"
    for name, age, pos, fin, pas, tak, vis, sta, ca, pa, club in src.execute(q):
        age, ca = int(age), int(ca)
        if not 16 <= age <= 39:
            continue
        pa = max(ca, min(100, int(pa or ca)))
        pool[pos_group(pos)].append((ca, name, age, (pos or '').strip(), fin, pas, tak, vis, sta, pa, (club or '').strip()))
    src.close()
    for g in pool:
        pool[g].sort(key=lambda p: (-p[0], p[1]))
    return pool


def assign_players(teams, pool, rng):
    """Once kulup bilgisi eslesenler, sonra yildizlar, sonra takim gucune en yakin oyuncular."""
    by_name = {t['name'].casefold(): t for t in teams}
    used = {g: set() for g in SQUAD}
    slots = {}  # mevki -> bos yerler [istenen guc, esitlik bozucu, takim, dolu mu], gucluden zayifa
    for g, quota in SQUAD.items():
        filled = {t['id']: 0 for t in teams}
        for i, p in enumerate(pool[g]):
            t = by_name.get(p[10].casefold())
            if t and filled[t['id']] < quota:
                t['squad'].append((g, p)); filled[t['id']] += 1; used[g].add(i)
        starters = max(1, round(quota * 0.5))  # ilk yarisi as kadro, kalani yedek
        slots[g] = [[team_target(t['strength'], t['r']) + (2 if k < starters else -5) + rng.gauss(0, 2.5),
                     rng.random(), t, False]
                    for t in teams for k in range(filled[t['id']], quota)]
        slots[g].sort(key=lambda s: (-s[0], s[1]))

    # Yildizlar (tum mevkiler, gucluden zayifa): en yuksek puanli takima; her yildiz sonraki sansini azaltir.
    open_slots = {g: {} for g in SQUAD}
    for g in SQUAD:
        for s in slots[g]:
            open_slots[g].setdefault(s[2]['id'], []).append(s)
    stars = {t['id']: 0 for t in teams}
    group_stars = {(t['id'], g): 0 for t in teams for g in SQUAD}
    elite = sorted(((p, g, i) for g in SQUAD for i, p in enumerate(pool[g]) if p[0] >= ELITE_CA and i not in used[g]),
                   key=lambda x: (-x[0][0], x[0][1]))
    for p, g, i in elite:
        free = [t for t in teams if open_slots[g].get(t['id'])]
        if not free:
            continue
        best = max(free, key=lambda t: team_target(t['strength'], t['r'])
                   - 2.0 * group_stars[t['id'], g] - 0.8 * stars[t['id']] + rng.gauss(0, 0.8))
        open_slots[g][best['id']].pop(0)[3] = True
        best['squad'].append((g, p)); used[g].add(i)
        group_stars[best['id'], g] += 1; stars[best['id']] += 1

    for g in SQUAD:  # kalan yerler: hedef guce en yakin oyuncu
        by_ca = {}
        for i, p in enumerate(pool[g]):
            if i not in used[g] and p[0] < ELITE_CA:
                by_ca.setdefault(p[0], []).append(i)
        for lst in by_ca.values():
            rng.shuffle(lst)
        for s in slots[g]:
            if s[3]:
                continue
            want = max(1, min(ELITE_CA - 1, round(s[0])))
            keys = [c for c, lst in by_ca.items() if lst]
            if not keys:
                raise SystemExit('Havuz yetersiz: ' + g)
            c = min(keys, key=lambda k: (abs(k - want), -k))
            s[2]['squad'].append((g, pool[g][by_ca[c].pop()]))


def load_real_names():
    p = os.path.join(HERE, 'teams_real.csv')
    out = {}
    if os.path.exists(p):
        with open(p, encoding='utf-8') as f:
            for r in csv.DictReader(f):
                out.setdefault(int(r['league_id']), []).append((int(r['rank']), r['name']))
    return {k: [n for _, n in sorted(v)] for k, v in out.items()}


REAL_NAMES = load_real_names()


def load_teams_for(league, rng):
    n = int(league['teams'])
    strength = int(league['strength'])
    names, budgets = [], []
    if league['name'] == 'Süper Lig':
        with open(os.path.join(HERE, 'teams_super_lig.csv'), encoding='utf-8') as f:
            rows = list(csv.DictReader(f))
        rows = rows[:n]
        for r in rows:
            names.append(r['name'].strip()); budgets.append(int(r['budget']))
    elif REAL_NAMES.get(int(league['id'])):
        for nm in REAL_NAMES[int(league['id'])][:n]:
            names.append(nm); budgets.append(0)  # butce asagida guce gore uretilir
        # 0 olan butceleri sirayla doldur
        base = strength * 6_000_000
        for i in range(len(budgets)):
            budgets[i] = int(base * (1.6 - 1.2 * i / max(n - 1, 1)) * rng.uniform(0.9, 1.1))
    # eksikleri uret: yer tutucu isimler (sonradan DB'de degistirilir)
    base = strength * 6_000_000
    while len(names) < n:
        i = len(names) + 1
        names.append(f"{league['country']} Takım {i}")
        budgets.append(int(base * (1.6 - 1.2 * (i - 1) / max(n - 1, 1)) * rng.uniform(0.9, 1.1)))
    return names, budgets


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--src', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--seed', type=int, default=42)
    a = ap.parse_args()
    rng = random.Random(a.seed)

    with open(os.path.join(HERE, 'leagues.csv'), encoding='utf-8') as f:
        leagues = list(csv.DictReader(f))
    leagues.sort(key=lambda l: -int(l['strength']))  # guclu ligler havuzun ustunden alir

    if os.path.exists(a.out):
        os.remove(a.out)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    db = sqlite3.connect(a.out)
    db.executescript("""
    CREATE TABLE Leagues(id INTEGER PRIMARY KEY, country TEXT, name TEXT, strength INTEGER);
    CREATE TABLE Teams(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, league_id INTEGER REFERENCES Leagues(id), budget INTEGER);
    CREATE TABLE Players(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, age INTEGER, team_id INTEGER REFERENCES Teams(id),
        position TEXT, grp TEXT, finishing INTEGER, passing INTEGER, tackling INTEGER, vision INTEGER, stamina INTEGER,
        ca INTEGER, pa INTEGER, value INTEGER, wage INTEGER);
    CREATE TABLE Competitions(id INTEGER PRIMARY KEY, name TEXT, kind TEXT, slots TEXT);
    CREATE INDEX idx_pl_team ON Players(team_id);
    CREATE INDEX idx_tm_league ON Teams(league_id);
    """)
    db.executemany("INSERT INTO Competitions VALUES(?,?,?,?)", [
        (1, 'UEFA Şampiyonlar Ligi', 'uefa', 'tablo:1-4 (güçlü ligler)'),
        (2, 'UEFA Avrupa Ligi', 'uefa', 'tablo:5-6'),
        (3, 'UEFA Konferans Ligi', 'uefa', 'tablo:7')])  # simulasyonu henuz yok

    teams = []  # her biri: dict(id, name, lig gucu, sira orani, listedeki butce, kadro)
    for lg in leagues:
        db.execute("INSERT INTO Leagues VALUES(?,?,?,?)", (int(lg['id']), lg['country'], lg['name'], int(lg['strength'])))
        names, budgets = load_teams_for(lg, rng)
        n = len(names)
        order = sorted(range(n), key=lambda i: -budgets[i])  # butceye gore guc sirasi
        rank = {team: r for r, team in enumerate(order)}
        for i in range(n):
            cur = db.execute("INSERT INTO Teams(name,league_id,budget) VALUES(?,?,?)", (names[i], int(lg['id']), budgets[i]))
            teams.append({'id': cur.lastrowid, 'name': names[i], 'league': lg['name'], 'strength': int(lg['strength']),
                          'r': rank[i] / max(n - 1, 1), 'listed': budgets[i], 'squad': []})

    assign_players(teams, load_pool(a.src), rng)

    n_players = 0
    for team in teams:
        total = 0
        for g, p in team['squad']:
            ca, name, age, pos, fin, pas, tak, vis, sta, pa, _ = p
            v = value_of(ca, age)
            total += v
            db.execute("INSERT INTO Players(name,age,team_id,position,grp,finishing,passing,tackling,vision,stamina,ca,pa,value,wage) "
                       "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                       (name, age, team['id'], pos, g, fin, pas, tak, vis, sta, ca, pa, v, int(v * 0.12)))
            n_players += 1
        # Butce = transfer kasasi. Super Lig listesi oranlari korunarak olceklenir; digerleri kadro degerine gore.
        budget = team['listed'] * LISTED_BUDGET_FACTOR if team['league'] == 'Süper Lig' else total * BUDGET_PER_VALUE
        db.execute("UPDATE Teams SET budget=? WHERE id=?", (int(round(budget, -5)), team['id']))
    n_teams = len(teams)
    db.commit(); db.execute('VACUUM'); db.close()
    print(f'Lig: {len(leagues)} | Takim: {n_teams} | Oyuncu: {n_players} | Boyut: {os.path.getsize(a.out)/1e6:.2f} MB')


if __name__ == '__main__':
    main()
