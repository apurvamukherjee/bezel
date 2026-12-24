#!/bin/bash
# Runs lab/run.sh for every new commit on check/app and pushes what it wrote to
# check/app-out. Stops after 25 quiet minutes.
set -u
QUIET=1500
last=""; since=$SECONDS
git config user.name "Apurva Mukherjee"; git config user.email "apurvan.337@gmail.com"
while :; do
  git fetch -q --depth 1 origin check/app || { sleep 10; continue; }
  head=$(git rev-parse FETCH_HEAD)
  if [ "$head" != "$last" ]; then
    git checkout -q -f "$head"; git clean -fdq
    OUT=/tmp/lab-out; rm -rf $OUT; mkdir -p $OUT
    start=$SECONDS
    bash lab/run.sh $OUT > $OUT/log.txt 2>&1
    echo "exit $? after $((SECONDS-start)) s" >> $OUT/log.txt
    echo "$head" > $OUT/commit; echo done > $OUT/stage
    rm -rf /tmp/lab-git; mkdir /tmp/lab-git
    ( cd /tmp/lab-git && git init -q && cp -R $OUT/. . && git add -A \
      && git -c user.name="Apurva Mukherjee" -c user.email="apurvan.337@gmail.com" commit -qm "check output" \
      && git push -qf "https://x-access-token:${GH_TOKEN:-}@github.com/$GITHUB_REPOSITORY" "HEAD:refs/heads/$OUT_BRANCH" )
    last=$head; since=$SECONDS
  elif [ $((SECONDS-since)) -gt $QUIET ]; then
    echo quiet; exit 0
  fi
  sleep 4
done
