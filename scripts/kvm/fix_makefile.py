p="/root/kvmbuild-ubuntu/linux-7.0.0/Makefile"
L=open(p).read().split("\n")
n=0
for i,l in enumerate(L):
    if l.strip().startswith("$(Q)$(MAKE) -f $(srctree)/scripts/Makefile.modfinal") and "KBUILD_BUILTIN" not in l:
        L[i]=l+" KBUILD_BUILTIN="
        n+=1
        print("patched line", i+1, repr(L[i]))
open(p,"w").write("\n".join(L))
print("n=",n)
