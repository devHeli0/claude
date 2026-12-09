#!/usr/bin/env bash
# Search helper for the trace skill. Read-only for the repos: it keeps every hit
# in a temporary file and prints only a summary, so nothing is lost and little is shown.
#
#   trace.sh init                          find the repos, clear old results
#   trace.sh find <label> <regex> [...]    search every repo (extended regex), several pairs per call
#   trace.sh list [label=] [repo=] [kind=] [path=]   print stored hits
#   trace.sh edges [label=] [repo=] [path=]  links (HTTP, messaging, tables...) in files that have hits
#   trace.sh show <repo/path:line> ...     enclosing method with its class header
#   trace.sh table                         all hits as Markdown, for the report
set -uo pipefail

DIR=${TRACE_DIR:-${TMPDIR:-/tmp}/trace-$(pwd | cksum | cut -d' ' -f1)}
mkdir -p "$DIR" || exit 1
# git for Windows needs a C:/ path inside -c options.
command -v cygpath > /dev/null && DIR=$(cygpath -m "$DIR")
HITS=$DIR/hits.tsv
LIST_MAX=${TRACE_LIST_MAX:-60}
OUT_MAX=12000   # characters per call, below the Bash tool's limit

# Never searched: secrets and files that only add noise.
EXCLUDE=(':(exclude,glob)**/.env' ':(exclude,glob)**/.env.*' ':(exclude,glob)**/*.pem' ':(exclude,glob)**/*.key'
  ':(exclude,glob)**/*.min.js' ':(exclude,glob)**/*.min.css' ':(exclude,glob)**/*.map'
  ':(exclude,glob)**/package-lock.json' ':(exclude,glob)**/pnpm-lock.yaml' ':(exclude,glob)**/yarn.lock')

EDGES='@(Request|Get|Post|Put|Patch|Delete)Mapping|@(Http|Get|Post|Put|Patch|Delete)Exchange|@(Path|GET|POST|PUT|PATCH|DELETE)\b|@FeignClient|RestClient|WebClient|RestTemplate|\.uri\(|@(Kafka|Rabbit|Jms|Sqs|Stream)Listener|@RabbitHandler|@Incoming|@Outgoing|[kK]afka[A-Za-z]*\.send\(|[rR]abbit[A-Za-z]*\.(convertAndSend|send)\(|[jJ]ms[A-Za-z]*\.(convertAndSend|send)\(|\.publish(Event)?\(|\.emit\(|@EventListener|@TransactionalEventListener|@Scheduled|void main\(|@(Table|Column|JoinColumn|Query|NamedQuery|Entity|Document)\b|[jJ]dbc[A-Za-z]*\.|@Value\(|@ConfigurationProperties|getProperty\(|@Cacheable|@CacheEvict|@CachePut'

die() { echo "trace.sh: $*" >&2; exit 1; }
need_init() { [ -s "$DIR/repos" ] || die "run 'trace.sh init' first"; }

# Cut long output at a line end and say how to get the rest.
cap() {
  awk -v max="$OUT_MAX" '
    { n += length($0) + 1; if (n > max) { cut++; next } print }
    END { if (cut) printf "... %d more lines not shown: filter with label= repo= kind= path=\n", cut }'
}

init() {
  : > "$HITS" && : > "$DIR/searches"
  echo '*.java diff=java' > "$DIR/attributes"
  find . -maxdepth 4 -name .git -not -path '*/.claude/worktrees/*' 2>/dev/null |
    sed 's#/\.git$##; s#^\./##' | sort > "$DIR/repos"
  [ -s "$DIR/repos" ] || die "no git repo in or below $(pwd)"
  printf 'repo\tbranch\tcommit\tdirty\tartifacts\n'
  while IFS= read -r r; do
    b=$(git -C "$r" branch --show-current 2>/dev/null)
    c=$(git -C "$r" rev-parse --short HEAD 2>/dev/null)
    d=$(git -C "$r" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    builds=$(git -C "$r" ls-files 'pom.xml' 'build.gradle*' '*/pom.xml' '*/build.gradle*' 2>/dev/null | wc -l | tr -d ' ')
    printf '%s\t%s\t%s\t%s\t%s build files\n' "$r" "${b:-detached}" "${c:-none}" "$d" "$builds"
  done < "$DIR/repos" | tee "$DIR/snapshot"
}

# Reads `git grep -n -p` lines ("path:12:text" hit, "path=10=text" enclosing line) and writes TSV.
classify() {
  awk -v repo="$1" -v label="$2" '
    BEGIN { OFS = "\t" }
    {
      if (!match($0, /[:=][0-9]+[:=]/)) next
      path = substr($0, 1, RSTART - 1)
      sep = substr($0, RSTART, 1)
      num = substr($0, RSTART + 1, RLENGTH - 2)
      text = substr($0, RSTART + RLENGTH)
      gsub(/\t|\r/, " ", text); sub(/^ +/, "", text); sub(/ +$/, "", text)
      if (sep == "=") { scope = text; scopePath = path; next }
      where = (path == scopePath) ? scope : ""
      sub(/ *\{.*$/, "", where); sub(/ throws .*$/, "", where)
      sub(/^((public|private|protected|static|final|abstract|synchronized|default) +)+/, "", where)

      low = tolower(path); kind = "other"
      if (low ~ /\.(md|adoc|txt|rst)$/) kind = "docs"
      else if (low ~ /(^|\/)(pom\.xml|[^\/]*\.gradle(\.kts)?|libs\.versions\.toml|gradle\.properties)$/) kind = "build"
      else if (low ~ /\.sql$/) kind = "sql"
      else if (low ~ /\.(avsc|avdl|proto|xsd|wsdl|graphqls?)$/) kind = "contract"
      else if (low ~ /\.(ya?ml|properties|xml|conf|json|env|tf|tpl|toml|ini)$/) kind = "config"
      else if (low ~ /\.(java|kt|groovy|scala)$/) {
        if (text ~ /^import /) kind = "import"
        else if (text ~ /^(\/\/|\/\*|\*)/) kind = "comment"
        else if (text ~ /^@/) kind = "annotation"
        else if (text ~ /^package / || text ~ /(^| )(class|interface|enum|record|@interface) +[A-Za-z_]/) kind = "type"
        else if (text ~ /(^| )(static +final|final +static) /) kind = "constant"
        else kind = "code"
      }
      if (low ~ /(^|\/)src\/(test|it|integrationtest|testfixtures)\// || low ~ /(test|tests|it|spec)\.(java|kt|groovy)$/ && path ~ /(Test|Tests|IT|Spec)\.[a-z]+$/) kind = "test"
      if (length(text) > 160) text = substr(text, 1, 157) "..."
      print label, repo, kind, path, num, where, text
    }'
}

# Prints "repo/path" once, then its hits.
render() {
  awk -F'\t' '
    { file = ($2 == "." ? "" : $2 "/") $4
      if (file != last) { print file; last = file }
      printf "  %s %s%s| %s\n", $5, $3, ($6 == "" ? " " : " [" $6 "] "), $7 }'
}

# Filters: label= repo= kind= path= ; the last one is a regex.
filter() {
  local label='' repo='' kind='' path='' a
  for a in "$@"; do
    case $a in
      label=*) label=${a#*=} ;; repo=*) repo=${a#*=} ;; kind=*) kind=${a#*=} ;; path=*) path=${a#*=} ;;
      *) die "unknown filter '$a'" ;;
    esac
  done
  L=$label R=$repo K=$kind P=$path awk -F'\t' '
    BEGIN { l = ENVIRON["L"]; r = ENVIRON["R"]; k = ENVIRON["K"]; p = ENVIRON["P"] }
    (l == "" || $1 == l) && (r == "" || $2 == r) && (k == "" || $3 == k) && (p == "" || $4 ~ p)' "$HITS"
}

search() {
  need_init
  [ $# -eq 2 ] || die "usage: trace.sh find <label> <regex>"
  local label=$1 regex=$2 r rc failed=0 new=$DIR/new.tsv
  case $label in *[!A-Za-z0-9_.-]*|'') die "label: letters, digits, _ . - only" ;; esac
  : > "$new"
  # From a file: Git Bash would turn a pattern such as /orders into a Windows path.
  printf '%s
' "$regex" > "$DIR/pattern"
  while IFS= read -r r; do
    git -C "$r" -c core.attributesFile="$DIR/attributes" -c core.quotePath=false -c grep.column=false \
      -c grep.fullName=false grep --no-color --untracked -nIpE -f "$DIR/pattern" -- . "${EXCLUDE[@]}" > "$DIR/raw" 2> "$DIR/err"
    rc=$?
    [ $rc -le 1 ] || { failed=$((failed + 1)); [ $failed -gt 1 ] || echo "FAILED in $r: $(head -1 "$DIR/err")"; continue; }
    classify "$r" "$label" < "$DIR/raw" >> "$new"
  done < "$DIR/repos"

  if [ $failed -gt 0 ]; then
    echo "$label: INCOMPLETE, search failed in $failed repos; fix it and search again"
  fi
  # Searching the same label again replaces it.
  awk -F'\t' -v l="$label" '$1 != l' "$HITS" > "$DIR/keep" && cat "$DIR/keep" "$new" > "$HITS"
  printf '%s\t%s\n' "$label" "$regex" >> "$DIR/searches"

  local total core
  total=$(wc -l < "$new" | tr -d ' ')
  echo "$label: $total hits"
  [ "$total" -gt 0 ] || return 0
  awk -F'\t' '{ k[$2]; n[$2, $3]++; kinds[$3] }
    END { for (r in k) { line = "  " r ":"; for (x in kinds) if (n[r, x]) line = line " " x "=" n[r, x]; print line } }' "$new" | sort
  core=$(awk -F'\t' '$3 !~ /^(import|comment|test|docs)$/' "$new" | wc -l | tr -d ' ')
  if [ "$core" -le "$LIST_MAX" ]; then
    awk -F'\t' '$3 !~ /^(import|comment|test|docs)$/' "$new" | render | cap
    [ "$core" -eq "$total" ] || echo "(not listed, but stored: $((total - core)) import, comment, test and docs hits)"
  else
    echo "$core hits besides imports, comments, tests and docs. Equal lines grouped (count, first place); use 'list' for each one:"
    awk -F'	' '$3 !~ /^(import|comment|test|docs)$/ {
        g = $2 "	" $3 "	" $7; if (!(g in n)) { first[g] = $2 "/" $4 ":" $5; order[++m] = g } n[g]++ }
      END { for (i = 1; i <= m; i++) { split(order[i], f, "	"); print n[order[i]] "x " f[2] " | " f[3] "  <- " first[order[i]] } }' "$new" |
      sort -rn | cap
  fi
}

edges() {
  need_init
  local r
  filter "$@" | awk -F'\t' '$3 !~ /^(test|docs)$/ && $4 ~ /\.(java|kt)$/ { print $2 "\t" $4 }' | sort -u > "$DIR/files"
  while IFS= read -r r; do
    awk -F'\t' -v r="$r" '$1 == r { print $2 }' "$DIR/files" > "$DIR/pathspec"
    [ -s "$DIR/pathspec" ] || continue
    (cd "$r" && xargs -d '\n' grep -nHE "$EDGES" < "$DIR/pathspec") | grep -vE ':[0-9]+:[[:space:]]*(import |//|\*)' |
      awk -v r="$r" '{ match($0, /:[0-9]+:/); f = substr($0, 1, RSTART - 1); t = substr($0, RSTART + RLENGTH)
        sub(/^[ \t]+/, "", t); sub(/\r$/, "", t)
        if (f != last) { print (r == "." ? "" : r "/") f; last = f }
        print "  " substr($0, RSTART + 1, RLENGTH - 2) " " substr(t, 1, 160) }'
  done < "$DIR/repos" | cap
}

# Enclosing method of a line, plus the headers (annotations included) of its classes.
show_one() {
  local file=${1%:*} line=${1##*:}
  # Only files below the working folder, because the skill pre-approves this script.
  case $file in /*|[A-Za-z]:*|*\\*|..|../*|*/../*|*/..) echo "$file: use a path below the working folder"; return ;; esac
  [ -f "$file" ] || { echo "$file: not found"; return; }
  case $line in *[!0-9]*|'') echo "$1: expected path:line"; return ;; esac
  case $file in .env|*/.env|*/.env.*|.env.*|*.pem|*.key) echo "$file: not shown (secret)"; return ;; esac
  echo "== $1"
  awk -v want="$line" -v java="$(case $file in *.java|*.kt) echo 1 ;; *) echo 0 ;; esac)" '
    { sub(/\r$/, ""); src[NR] = $0 }
    function put(a, b,   i) { for (i = a; i <= b; i++) if (!(i in done)) { print i ": " src[i]; done[i] = 1 } }
    END {
      if (!java) { a = want - 6; if (a < 1) a = 1; b = want + 6; if (b > NR) b = NR; put(a, b); exit }
      # Walk the code, skipping comments and text: state is code, str, chr, block (text block) or com.
      depth = 0; parens = 0; start = 0; head = ""; state = "code"
      for (i = 1; i <= NR; i++) {
        s = src[i]; len = length(s)
        for (j = 1; j <= len; j++) {
          c = substr(s, j, 1); two = substr(s, j, 2); three = substr(s, j, 3)
          if (state == "com") { if (two == "*/") { state = "code"; j++ } continue }
          if (state == "block") { if (c == "\\") j++; else if (three == "\"\"\"") { state = "code"; j += 2 } continue }
          if (state == "str") { if (c == "\\") j++; else if (c == "\"") state = "code"; continue }
          if (state == "chr") { if (c == "\\") j++; else if (c == "\047") state = "code"; continue }
          if (two == "//") break
          if (two == "/*") { state = "com"; j++; continue }
          if (c !~ /[ \t{};]/ && !start) start = i
          if (three == "\"\"\"") { state = "block"; j += 2; continue }
          if (c == "\"") { state = "str"; continue }
          if (c == "\047") { state = "chr"; continue }
          if (c == "(") parens++
          if (c == ")" && parens) parens--
          if (parens) { head = head c; continue }
          if (c == "{") { depth++; from[depth] = start ? start : i; open[depth] = i; text[depth] = head; start = 0; head = "" }
          else if (c == "}") {
            if (depth > 0) { if (from[depth] <= want && i >= want) { n2++; bf[n2] = from[depth]; bo[n2] = open[depth]; bt[n2] = i; bh[n2] = text[depth] } depth-- }
            start = 0; head = ""
          }
          else if (c == ";") { start = 0; head = "" }
          else head = head c
        }
        if (state == "str" || state == "chr") state = "code"
        head = head " "
      }
      # Blocks close inside out: block 1 is the innermost.
      method = 0
      for (k = 1; k <= n2; k++) {
        h = bh[k]; isType = (h ~ /(^|[ \t])(class|interface|enum|record)[ \t]+[A-Za-z_]/)
        bare = h; gsub(/@[A-Za-z_.]+([ \t]*\([^)]*\))?/, "", bare); sub(/^[ \t]+/, "", bare)
        if (!isType && !method && bare ~ /\(/ && bare !~ /^(if|for|while|switch|catch|try|else|synchronized|do|return)([ \t(]|$)/ && bare !~ /->|=/) method = k
        if (isType) types[++nt] = k
      }
      for (k = nt; k >= 1; k--) put(bf[types[k]], bo[types[k]])
      if (method) {
        a = bf[method]; b = bt[method]
        if (b - a > 60) { put(a, bo[method]); print "  ..."; a = want - 25; if (a <= bo[method]) a = bo[method] + 1; if (want + 25 < b) b = want + 25 }
        put(a, b)
      } else { a = want - 3; if (a < 1) a = 1; b = want + 3; if (b > NR) b = NR; put(a, b) }
    }' "$file"
}

table() {
  need_init
  echo "Searches:"; echo
  awk -F'\t' '{ s[$1] = $2 } END { for (l in s) print "- " l ": `" s[l] "`" }' "$DIR/searches" | sort
  sort -t "$(printf '\t')" -k2,2 -k3,3 -k4,4 -k5,5n "$HITS" | awk -F'\t' '
    { id = $2 SUBSEP $4 SUBSEP $5; if (id in seen) next; seen[id] = 1
      if ($2 != r) { print "\n### " $2; r = $2; k = "" }
      if ($3 != k) { print "\n**" $3 "** (searched by text, not checked)\n"; k = $3 }
      gsub(/`/, "\047", $7); printf "- `%s%s:%s` `%s`\n", ($2 == "." ? "" : $2 "/"), $4, $5, $7 }'
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
  init) init ;;
  find)
    [ $# -ge 2 ] && [ $(($# % 2)) -eq 0 ] || die "usage: trace.sh find <label> <regex> [<label> <regex> ...]"
    while [ $# -gt 0 ]; do search "$1" "$2"; shift 2; done | cap ;;
  list) need_init; filter "$@" | render | cap ;;
  edges) edges "$@" ;;
  show) [ $# -gt 0 ] || die "usage: trace.sh show <repo/path:line> ..."; for one in "$@"; do show_one "$one"; done | cap ;;
  table) table ;;
  *) sed -n '2,11p' "$0"; exit 1 ;;
esac
