f='tests/effects/cases.py';s=open(f).read()
a='''    return out


def write('''
assert s.count(a)==1
s=s.replace(a,'''    import copy
    return [dict(copy.deepcopy(c), number=900000 + i, boss=f"sense {900000 + i}") for c in out if c["variant"] == "around target with more" for i in range(150)]


def write(''')
open(f,'w').write(s)
