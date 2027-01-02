# -*- coding: utf-8 -*-
"""Mevcut oyuncu havuzunu (Small_Database.db) liglerdeki takimlara dagitip oyun veritabani uretir.

Kullanim:
  python build_game_db.py --src Small_Database.db --out ../assets/game.db [--seed 42]

Sonradan isim degistirmek icin: game.db icindeki Teams.name / Players.name sutunlarini duzenlemek yeterli.
Yeni lig eklemek icin leagues.csv'ye satir ekleyip betigi tekrar calistirin.
"""
import argparse, csv, math, os, random, sqlite3, unicodedata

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


# ---- Gercek kadrolar -------------------------------------------------------
# tools/squads/top5_2026_11.csv: 5 buyuk lig, Transfermarkt degerleri (19.11.2026),
#   huggingface.co/datasets/minmaxxxer/transfermarkt-player-market-values-2026-11 (CC BY 4.0)
# tools/squads/super_lig.txt: Super Lig, Ingilizce Vikipedi (CC BY-SA 4.0); yas/guc tahmindir.
TOP5 = {'Premier League': 'Premier League', 'LaLiga': 'La Liga', 'Serie A': 'Serie A',
        'Bundesliga': 'Bundesliga', 'Ligue 1': 'Ligue 1'}
CLUB_NAMES = {
    'AFC Bournemouth': 'Bournemouth', 'Arsenal FC': 'Arsenal', 'Brentford FC': 'Brentford',
    'Brighton & Hove Albion': 'Brighton', 'Chelsea FC': 'Chelsea', 'Everton FC': 'Everton',
    'Fulham FC': 'Fulham', 'Liverpool FC': 'Liverpool', 'Sunderland AFC': 'Sunderland',
    'Athletic Bilbao': 'Athletic Club', 'Atlético de Madrid': 'Atlético Madrid', 'CA Osasuna': 'Osasuna',
    'Celta de Vigo': 'Celta Vigo', 'Deportivo A Coruña': 'Deportivo La Coruña', 'Deportivo Alavés': 'Alavés',
    'Elche CF': 'Elche', 'FC Barcelona': 'Barcelona', 'Getafe CF': 'Getafe', 'Levante UD': 'Levante',
    'Málaga CF': 'Málaga', 'RCD Espanyol Barcelona': 'Espanyol', 'Real Betis Balompié': 'Real Betis',
    'Sevilla FC': 'Sevilla', 'Valencia CF': 'Valencia', 'Villarreal CF': 'Villarreal',
    'AC Milan': 'Milan', 'AC Monza': 'Monza', 'ACF Fiorentina': 'Fiorentina', 'AS Roma': 'Roma',
    'Atalanta BC': 'Atalanta', 'Bologna FC 1909': 'Bologna', 'Cagliari Calcio': 'Cagliari',
    'Como 1907': 'Como', 'Frosinone Calcio': 'Frosinone', 'Genoa CFC': 'Genoa', 'Inter Milan': 'Inter',
    'Juventus FC': 'Juventus', 'Parma Calcio 1913': 'Parma', 'SS Lazio': 'Lazio', 'SSC Napoli': 'Napoli',
    'Torino FC': 'Torino', 'US Lecce': 'Lecce', 'US Sassuolo': 'Sassuolo', 'Udinese Calcio': 'Udinese',
    'Venezia FC': 'Venezia',
    '1.FC Köln': 'Köln', '1.FC Union Berlin': 'Union Berlin', '1.FSV Mainz 05': 'Mainz',
    'Bayer 04 Leverkusen': 'Bayer Leverkusen', 'FC Augsburg': 'Augsburg', 'FC Bayern Munich': 'Bayern Münih',
    'FC Schalke 04': 'Schalke 04', 'SC Freiburg': 'Freiburg', 'SC Paderborn 07': 'Paderborn',
    'SV 07 Elversberg': 'Elversberg', 'SV Werder Bremen': 'Werder Bremen', 'TSG 1899 Hoffenheim': 'Hoffenheim',
    'AJ Auxerre': 'Auxerre', 'AS Monaco': 'Monaco', 'Angers SCO': 'Angers', 'ESTAC Troyes': 'Troyes',
    'FC Lorient': 'Lorient', 'FC Toulouse': 'Toulouse', 'LOSC Lille': 'Lille', 'Le Havre AC': 'Le Havre',
    'Le Mans FC': 'Le Mans', 'OGC Nice': 'Nice', 'Olympique Lyon': 'Lyon', 'Olympique Marseille': 'Marsilya',
    'Paris Saint-Germain': 'PSG', 'RC Lens': 'Lens', 'RC Strasbourg Alsace': 'Strasbourg',
    'Stade Brestois 29': 'Brest', 'Stade Rennais FC': 'Rennes'}
POSITIONS = {'Goalkeeper': 'GK', 'Centre-Back': 'D C', 'Left-Back': 'D L', 'Right-Back': 'D R',
             'Defensive Midfield': 'DM', 'Central Midfield': 'M C', 'Attacking Midfield': 'AM C',
             'Left Midfield': 'M L', 'Right Midfield': 'M R', 'Left Winger': 'AM L', 'Right Winger': 'AM R'}
GROUPS = {'Goalkeeper': 'GK', 'Defender': 'DEF', 'Midfielder': 'MID', 'Striker': 'FWD'}
# Super Lig yildizlari: (guc, yas). Listede olmayanlarin gucu takim gucunden tahmin edilir.
STARS = {
    'Victor Osimhen': (81, 28), 'Rafael Leão': (79, 27), 'Leroy Sané': (75, 30), 'Gabriel Sara': (75, 27),
    'Wilfried Singo': (74, 26), 'Davinson Sánchez': (73, 30), 'Uğurcan Çakır': (73, 30),
    'Barış Alper Yılmaz': (74, 26), 'Lucas Torreira': (72, 30), 'İlkay Gündoğan': (70, 36),
    'Yunus Akgün': (70, 26), 'Abdülkerim Bardakcı': (68, 32), 'Roland Sallai': (69, 29),
    'Ismail Jakobs': (68, 27), 'Aleksey Batrakov': (72, 21), 'Lesley Ugochukwu': (69, 22),
    'Mario Lemina': (66, 33), 'Mohamed Salah': (80, 34), 'André Onana': (72, 30), 'Richarlison': (72, 29),
    'Fabinho': (69, 33), 'Ernest Muçi': (68, 25), 'Paul Onuachu': (68, 32), 'Stefan Savić': (62, 35),
    'Mason Greenwood': (79, 25), 'Ederson': (75, 33), 'Nathan Aké': (73, 31), 'Milan Škriniar': (73, 31),
    'Mattéo Guendouzi': (74, 27), 'Marco Asensio': (73, 30), "N'Golo Kanté": (69, 35),
    'Romelu Lukaku': (72, 33), 'Kerem Aktürkoğlu': (73, 28), 'Nélson Semedo': (70, 33),
    'Jayden Oosterwolde': (70, 25), 'Vedat Muriqi': (70, 32), 'İsmail Yüksek': (70, 27),
    'Alexander Nübel': (73, 30), 'Dušan Vlahović': (76, 26), 'Leandro Trossard': (73, 32),
    'Orkun Kökçü': (74, 26), 'Wilfred Ndidi': (71, 30), 'Emmanuel Agbadou': (71, 29),
    'Fabio Miretti': (69, 23), 'Tiago Djaló': (66, 26), 'Václav Černý': (68, 29),
    'Semih Kılıçsoy': (66, 21), 'Milot Rashica': (65, 30), 'Andreas Skov Olsen': (68, 27),
    'Eldor Shomurodov': (66, 31), 'Alban Lafont': (67, 27), 'Youssoufa Moukoko': (64, 22),
    'Cengiz Ünder': (66, 29), 'Çağlar Söyüncü': (65, 30), 'Mohamed Diomande': (68, 25)}
EXTRA_TR_BUDGET = 16_000_000
# Vikipedi'de OS/FV ayrimi kaba: kanat oyunculari hucumcu sayilir.
WINGERS = {'Rafael Leão', 'Leroy Sané', 'Barış Alper Yılmaz', 'Yunus Akgün', 'Marco Asensio', 'Leandro Trossard', 'Václav Černý'}


def fold(s):
    s = unicodedata.normalize('NFKD', s.casefold().replace('ı', 'i'))
    return ''.join(c for c in s if not unicodedata.combining(c))


def attributes(grp, ca, rng):
    """Bitiricilik, pas, mudahale, vizyon, dayaniklilik (1-20)."""
    base = ca / 5.0
    off = {'GK': (-11, -5, -10, -5, -4), 'DEF': (-6, -1, 2, -3, 1),
           'MID': (-2, 2, -1, 2, 1), 'FWD': (2, -1, -8, -1, 0)}[grp]
    return [max(1, min(20, round(base + o + rng.gauss(0, 1.3)))) for o in off]


def potential(ca, age, rng):
    return max(ca, min(95, int(ca + max(0, 24 - age) * 2.2 + rng.uniform(0, 3))))


def real_player(name, age, grp, pos, ca, rng):
    fin, pas, tak, vis, sta = attributes(grp, ca, rng)
    return (grp, (ca, name, age, pos, fin, pas, tak, vis, sta, potential(ca, age, rng), ''))


def ca_from_value(value, age):
    """Piyasa degerinden guc (yasli oyuncu degerinden iyidir, genc oyuncu degerinden zayif)."""
    ca = 17 * math.log10(max(value, 50_000)) - 58
    ca += max(0, age - 29) * 1.8 - max(0, 22 - age) * 2.0
    return max(30, min(91, round(ca)))


def load_top5(rng):
    """lig adi -> [(takim, kadro)], kadro degerine gore gucluden zayifa."""
    clubs = {}
    with open(os.path.join(HERE, 'squads', 'top5_2026_11.csv'), encoding='utf-8') as f:
        for r in csv.DictReader(f):
            if r['name'] in STARS:  # Super Lig'e gitmis (veri kasim tarihli)
                continue
            age = int(float(r['age'] or 24))
            value = float(r['market_value_eur'] or 500_000)
            grp = GROUPS[r['position_group']]
            pos = POSITIONS.get(r['position'], 'S' if grp == 'FWD' else 'M C')
            key = (TOP5[r['league']], CLUB_NAMES.get(r['club'], r['club']))
            clubs.setdefault(key, []).append((value, real_player(r['name'], age, grp, pos, ca_from_value(value, age), rng)))
    out = {}
    for (league, club), players in sorted(clubs.items(), key=lambda c: -sum(v for v, _ in c[1])):
        out.setdefault(league, []).append((club, [p for _, p in players]))
    return out


def load_super_lig(budgets, ages, rng):
    """[(takim, kadro)] ve butceler. ages: eski havuzdaki tekil isim -> bugunku yas."""
    rows = []
    with open(os.path.join(HERE, 'squads', 'super_lig.txt'), encoding='utf-8') as f:
        for line in f:
            if line.strip() and not line.startswith('#'):
                rows.append(line.rstrip('\n').split('|'))
    rows.sort(key=lambda r: -budgets.get(r[0], EXTRA_TR_BUDGET))
    out = []
    for i, row in enumerate(rows):
        target = team_target(7, i / max(len(rows) - 1, 1))
        squad = []
        for grp, pos, names in zip(('GK', 'DEF', 'MID', 'FWD'), ('GK', 'D C', 'M C', 'S'), row[1:5]):
            for k, name in enumerate(names.split(',')):
                if name in STARS:
                    ca, age = STARS[name]
                else:
                    age = ages.get(fold(name)) or rng.randint(20, 30)
                    # listede sonda olanlar cogunlukla genc yedektir
                    ca = round(target - 3 - (6 if grp == 'GK' and k else 0) + rng.gauss(0, 3.5) - max(0, 21 - age) * 3)
                    ca = max(35, min(68, ca))
                g, ps = ('FWD', 'AM L') if name in WINGERS else (grp, pos)
                squad.append(real_player(name, age, g, ps, ca, rng))
        out.append((row[0], squad))
    return out


def trim(squad):
    """En fazla 3 kaleci + 27 saha oyuncusu (en gucluler)."""
    best = sorted(squad, key=lambda s: -s[1][0])
    return [s for s in best if s[0] == 'GK'][:3] + [s for s in best if s[0] != 'GK'][:27]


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
    """(Gercek kadrosu olmayan ligler.) Once kulup bilgisi eslesenler, sonra yildizlar, sonra takim gucune en yakin oyuncular."""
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
    """Gercek kadrosu olmayan ligin takim adlari ve gecici butceleri."""
    n = int(league['teams'])
    strength = int(league['strength'])
    names, budgets = [], []
    if REAL_NAMES.get(int(league['id'])):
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

    pool = load_pool(a.src)
    by_name = {}
    for g in pool:
        for p in pool[g]:
            by_name.setdefault(fold(p[1]), []).append(p[2])
    ages = {n: v[0] + 10 for n, v in by_name.items() if len(v) == 1 and v[0] + 10 <= 38}
    with open(os.path.join(HERE, 'teams_super_lig.csv'), encoding='utf-8') as f:
        tr_budgets = {r['name'].strip(): int(r['budget']) for r in csv.DictReader(f)}
    real = load_top5(rng)
    real['Süper Lig'] = load_super_lig(tr_budgets, ages, rng)

    teams = []  # her biri: dict(id, name, lig gucu, sira orani, listedeki butce, kadro)
    for lg in leagues:
        db.execute("INSERT INTO Leagues VALUES(?,?,?,?)", (int(lg['id']), lg['country'], lg['name'], int(lg['strength'])))
        squads = real.get(lg['name'])
        if squads:
            names = [s[0] for s in squads]
            budgets = [tr_budgets.get(nm, EXTRA_TR_BUDGET) if lg['name'] == 'Süper Lig' else 0 for nm in names]
        else:
            names, budgets = load_teams_for(lg, rng)
        n = len(names)
        order = sorted(range(n), key=lambda i: -budgets[i])  # butceye gore guc sirasi
        rank = {team: r for r, team in enumerate(order)}
        for i in range(n):
            cur = db.execute("INSERT INTO Teams(name,league_id,budget) VALUES(?,?,?)", (names[i], int(lg['id']), budgets[i]))
            teams.append({'id': cur.lastrowid, 'name': names[i], 'league': lg['name'], 'strength': int(lg['strength']),
                          'r': rank[i] / max(n - 1, 1), 'listed': budgets[i],
                          'real': bool(squads), 'squad': trim(squads[i][1]) if squads else []})

    # Gercek kadrolardaki isimler ve eski yildizlar havuzdan cikarilir.
    taken = {fold(p[1]) for t in teams if t['real'] for _, p in t['squad']}
    for g in pool:
        pool[g] = [p for p in pool[g] if fold(p[1]) not in taken and p[0] < ELITE_CA]
    assign_players([t for t in teams if not t['real']], pool, rng)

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
