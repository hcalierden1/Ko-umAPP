import csv, sys, os, json
D, mapf, out = sys.argv[1], sys.argv[2], sys.argv[3]
want = {}
rows = []
for line in open(mapf, encoding='utf-8'):
    line = line.strip()
    if not line: continue
    fid, name, aliases, portions = line.split('|')
    rows.append((fid, name, aliases, portions)); want[fid] = {}
desc = {r['fdc_id']: r['description'] for r in csv.DictReader(open(os.path.join(D,'food.csv'), encoding='utf-8')) if r['fdc_id'] in want}
ids = {'1008':'kcal','1003':'p','1005':'c','1004':'f'}
for r in csv.DictReader(open(os.path.join(D,'food_nutrient.csv'), encoding='utf-8')):
    if r['fdc_id'] in want and r['nutrient_id'] in ids:
        want[r['fdc_id']][ids[r['nutrient_id']]] = float(r['amount'])
def q(s): return "'" + s.replace(chr(92), chr(92)*2).replace("'", chr(92) + "'").replace('$', chr(92) + '$') + "'"
def n(x): 
    s = ('%.2f' % x).rstrip('0').rstrip('.')
    return s if '.' in s else s + '.0'
L = ["// GENERATED from USDA FoodData Central, SR Legacy (April 2018), public domain.",
     "// Energy and macros per 100 g exactly as published; do not edit by hand.",
     "// Each entry keeps its FDC id so the value can be checked at",
     "// https://fdc.nal.usda.gov/food-details/<id>/nutrients",
     "import '../models/food_item.dart';", "",
     "const usdaFoods = <GenericFood>["]
seen=set()
for fid, name, aliases, portions in rows:
    if fid in seen: sys.exit('dup '+fid)
    seen.add(fid)
    v = want[fid]
    if fid not in desc or 'kcal' not in v: sys.exit('missing '+fid+' '+name)
    ps = []
    for p in portions.split(';'):
        lab, g = p.rsplit('=',1); ps.append(f"({q(lab)}, {n(float(g))})")
    al = [a.strip() for a in aliases.split(',') if a.strip()]
    L.append(f"  GenericFood({fid}, {q(name)}, {q(desc[fid])}, kcal: {n(v['kcal'])}, protein: {n(v.get('p',0))}, carbs: {n(v.get('c',0))}, fat: {n(v.get('f',0))},")
    L.append(f"      aliases: [{', '.join(q(a) for a in al)}], portions: [{', '.join(ps)}]),")
L.append("];")
open(out,'w',encoding='utf-8',newline='\n').write('\n'.join(L)+'\n')
print(len(rows),'foods')
