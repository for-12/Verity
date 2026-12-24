# Plants one contract bug at a time and expects the harness to fail.
cd "$GITHUB_WORKSPACE/contracts/escrow-gate-v2/src"; mkdir -p ~/v515; ONLY="$1"; cp lib.rs ~/v515/lib.orig; T=test/proptest_lifecycle.rs; cp $T ~/v515/t.orig
run() { case "$1" in "$ONLY"*) ;; *) return;; esac
  cp ~/v515/lib.orig lib.rs; cp ~/v515/t.orig $T
  perl -0pi -e "$3" $2
  if cmp -s lib.rs ~/v515/lib.orig && cmp -s $T ~/v515/t.orig; then echo "$1: NOT APPLIED"; return; fi
  touch lib.rs $T
  (cd ../..; PROPTEST_MAX_SHRINK_ITERS=0 timeout 1500 cargo test --locked -p escrow-gate-v2 --lib -- proptest_lifecycle_every > ~/v515/mut.log 2>&1) && echo "$1: SURVIVED" || echo "$1: caught: $(grep -m1 -E '^Test failed|never happened|^error\[' ~/v515/mut.log | cut -c1-230)"
}
run "keep 1 stroop on a proof" lib.rs 's/let total = sub\n\s+\.bond_amount/let total = sub\n.bond_amount\n.checked_sub(if sub.resolution_method == ResolutionMethod::ZkProof { 1 } else { 0 })\n.ok_or(Error::Overflow)?/'
run "pay the treasury the challenger share" lib.rs 's/pay\(&chal\.challenger, to_challenger\);\n(\s+)pay\(&treasury, remainder\);/pay(&chal.challenger, chal.bond);\n$1pay(&treasury, remainder + challenger_share);/'
run "skip the input check" lib.rs 's/if proven\.input_hash != sub\.input_hash/if false/'
run "ignore the verifier" lib.rs 's/(verifier::verify_receipt\([^;]*\))\?;/let _ = $1;/'
run "invert the proof verdict" lib.rs 's/proven\.output_hash == sub\.claimed_output_hash/proven.output_hash != sub.claimed_output_hash/'
run "record the wrong method" lib.rs 's/chal\.resolution_method = ResolutionMethod::ZkProof/chal.resolution_method = ResolutionMethod::ReexecutionConsensus/'
run "slash the right voters" lib.rs 's/if recorded_vote != wrong \{/if recorded_vote == wrong {/'
run "invariant 7 on, contract unchanged" $T 's/CONSENSUS_WAITS_FOR_WINDOW: bool = false/CONSENSUS_WAITS_FOR_WINDOW: bool = true/'
cp ~/v515/lib.orig lib.rs; cp ~/v515/t.orig $T
