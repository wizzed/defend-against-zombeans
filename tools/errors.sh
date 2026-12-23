# Sourced by the test runners. errors: reads a test's output, prints its failures and script errors.
# A test that provokes an engine error on purpose prints "EXPECTED ERROR  <part of its text>" first. Each such line
# excuses exactly one matching SCRIPT ERROR; any other still shows, and so does an expected one that never came.
errors() {
  awk '/^EXPECTED ERROR  /{ want[substr($0, 17)]++; next }
    /^ *FAIL/{ print; next }
    /SCRIPT ERROR/{ e[++n] = $0 }
    END {
      for (i = 1; i <= n; i++) {
        hit = 0
        for (w in want) if (want[w] > 0 && index(e[i], w)) { want[w]--; hit = 1; break }
        if (!hit) print e[i]
      }
      for (w in want) if (want[w] > 0) print "FAIL  expected error never came: " w
    }'
}
export -f errors
