# Runs the curl form of the guide on a Mac, in zsh. The Crosslink program is never started.
C=$GITHUB_WORKSPACE/check; T=$RUNNER_TEMP/out; mkdir -p $T
head_() { print; print -r -- "=== $1" }
cmp_() { python3 $C/compare.py $T/out.txt $C/expected/L$1.txt $2 }
sw_vers; uname -m; print "zsh $ZSH_VERSION"; curl --version | head -1; which -a curl

head_ 'Step 1: digest'
cd ~/Downloads && F=zebra-crosslink_v23_macos
curl -sSL -o $F https://github.com/ShieldedLabs/crosslink_monolith/releases/download/v23/$F
which -a shasum sha256sum
print -- '--- shasum -a 256'; shasum -a 256 $F
print -- '--- sha256sum'; sha256sum $F; /sbin/sha256sum $F
print -- '--- shasum -c, right digest and wrong digest'
print "00f723eae773a50dd8438f21050a6f9e15563dbe7a57b7abbb649e079e494277  $F" | shasum -a 256 -c
print "10f723eae773a50dd8438f21050a6f9e15563dbe7a57b7abbb649e079e494277  $F" | shasum -a 256 -c

head_ 'File facts (nothing is started)'
file $F; lipo -archs $F; otool -l $F | grep -A4 LC_BUILD_VERSION
codesign -dv $F 2>&1; otool -L $F | grep -v '/usr/lib/\|/System/'
ls -l $F; [[ -x $F ]] && print 'can be started before chmod' || print 'not executable before chmod'
chmod +x $F; ls -l $F; [[ -x $F ]] && print 'executable after chmod +x'

head_ 'Folders and settings file'
for d in ~/Library/Preferences ~/Library/Caches ~/Library/"Application Support" ~/Library/Caches/zebra; do [[ -d $d ]] && print "there:   $d" || print "missing: $d"; done
python3 $C/toml_check.py ~/Library/Preferences/crosslink_s1_v2_zebrad.toml

sed 's|~/.cache/zebra/.cookie|~/Library/Caches/zebra/.cookie|' $C/blocks/L467.sh > $T/mac.sh
print; cat $T/mac.sh
head_ 'curl before the app has run'
source $T/mac.sh < /dev/null 2>&1; print "exit $?"

STAKE_WAIT=5 python3 $C/mock.py ~/Library/Caches/zebra/.cookie $T/log.txt & 
for i in {1..40}; do [[ -s ~/Library/Caches/zebra/.cookie ]] && break; sleep 0.5; done; sleep 1
nc -z 127.0.0.1 8232 && print 'server is up' || { print 'SERVER NOT UP'; exit 1 }
head_ 'curl with the macOS path'
source $T/mac.sh > $T/out.txt 2>$T/err.txt; print "exit $?"; cat $T/out.txt; print; cmp_ 429 --start
for p in getblockcount:202 wallet_spendable_funds:291 wallet_staking_positions:363; do
  print -- "--- ${p%:*}"; sed "s/get_tfl_recency_status/${p%:*}/" $T/mac.sh > $T/x.sh; source $T/x.sh > $T/out.txt 2>/dev/null; cat $T/out.txt; print; cmp_ ${p#*:}
done
print -- '--- requestfaucetdonation, only the name changed'
sed "s/get_tfl_recency_status/requestfaucetdonation/" $T/mac.sh > $T/x.sh; source $T/x.sh 2>/dev/null; print
print -- '--- requestfaucetdonation, params filled in'
sed -e "s/get_tfl_recency_status/requestfaucetdonation/" -e 's/"params": \[\]/"params": [{"address":"utest1madeupaddressfortest"}]/' $T/mac.sh > $T/x.sh; cat $T/x.sh; source $T/x.sh > $T/out.txt 2>/dev/null; cat $T/out.txt; print; cmp_ 265
head_ 'typed into an interactive zsh'
zsh -f -i < $T/mac.sh 2>/dev/null | cut -c1-200
head_ 'curl exactly as printed (Linux path) on this Mac'
source $C/blocks/L467.sh < /dev/null 2>&1; print; print "exit $?"
head_ 'curl without --user'
sed -e 's/^curl --user.*/curl \\/' $T/mac.sh > $T/x.sh; source $T/x.sh 2>/dev/null; print
head_ 'wrong password'
sed -e 's/^curl --user.*/curl --user "__cookie__:wrong" \\/' $T/mac.sh > $T/x.sh; source $T/x.sh 2>/dev/null; print
head_ 'new password after a restart, same command'
curl -s http://127.0.0.1:8299/rotate > /dev/null; source $T/mac.sh 2>/dev/null | cut -c1-120

head_ 'Variables in front of a command (the page gives this for Linux), with env in place of the program'
ZEBRA_MINING__INTERNAL_MINER=true ZEBRA_MINING__INTERNAL_MINER_THREADS=4 env | grep ZEBRA_MINING

head_ 'Stake call, answered after 5 seconds (250 in the run before), no time limit given'
sed -e "s/get_tfl_recency_status/wallet_staking_action/" -e 's/"params": \[\]/"params": [{"CreateNewDelegationBond":{"amount_zats":1000000,"target_finalizer":"zfinv1madeup"}}]/' $T/mac.sh > $T/x.sh
S=$SECONDS; source $T/x.sh 2>/dev/null; print; print "ended after $((SECONDS-S)) seconds"
head_ 'What the server saw'
cat $T/log.txt
curl -s http://127.0.0.1:8299/quit > /dev/null; rm ~/Downloads/$F
exit 0
