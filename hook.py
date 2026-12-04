import sys,re
path=sys.argv[1]
src=open(path,encoding='utf8').read().split('\n')
HOOK='    invoke-static/range {p0 .. p1}, Ldev/jason/gboardpatches/extension/frostedglass/GboardLiquidGlass;->draw(Landroid/graphics/drawable/Drawable;Landroid/graphics/Canvas;)V'
out=[];inm=False;n=0
for line in src:
    if line.startswith('.method') and ' draw(Landroid/graphics/Canvas;)V' in line: inm=True
    if inm and line.strip()=='return-void':
        out.append(HOOK);n+=1
    if line.startswith('.end method'): inm=False
    out.append(line)
if n==0: sys.exit('ERROR: draw() not found / no return-void')
if any('GboardLiquidGlass;->draw' in l for l in src): sys.exit('ERROR: hook already present')
open(path,'w',encoding='utf8').write('\n'.join(out))
print('hook inserted at',n,'return-void')
