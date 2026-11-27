# Brief: merging MightyScape's copies into our forks (shared by all agents)

David approved (2026-11-27) a private forge copy of MightyScape
(`/home/david/store/code/sandbranch/mightyscape`, remote origin =
git.katalyst.now/david/mightyscape, upstream = gitea.fablabchemnitz.de
FabLab_Chemnitz/mightyscape-1.2). Branch `sandbranch` will carry our fixed
extensions in place of MightyScape's copies. Our forks stay the source of
truth: a sync script (written by the lead, not you) copies the fork's code
into the MightyScape folder and keeps MightyScape's .inx id, name and
submenu.

So before syncing, each fork must contain everything good that Mario
Voigt (FabLab Chemnitz) added to his copy, or the sync would throw his
work away.

## Your job, per extension

1. Read `extensions/fablabchemnitz/<folder>/meta.json` in the MightyScape
   clone (do NOT edit or commit anything in that clone) and the folder's
   git history (`git log -p -- extensions/fablabchemnitz/<folder>`).
2. Find what Mario changed relative to the original author's code. The
   original is in our fork's history (upstream master / origin master,
   see `git -C <fork> branch -a`). Diff MightyScape's .py and .inx
   against the upstream version nearest to what he imported, ignoring
   cosmetic changes (ids, menu names, doc URLs, whitespace).
3. Classify each real change: (a) already covered by our fix, (b) a real
   improvement or feature we lack, (c) something our fix makes wrong or
   obsolete.
4. Port every (b) into the fork's `inkscape-1.4` branch (svg2fcsketch:
   `master`), with a test where it is behaviour, keep the existing tests
   green, push, check CI is green (`gh run watch`). Commits: git user
   David / sandquist@gmail.com, message ends with
   `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
5. Work out the file mapping fork -> MightyScape folder (file names
   differ, e.g. applytransform.py -> apply_transformations.py; extra
   modules; how the .inx's `<command>` names the script). Check whether
   MightyScape's .inx has params ours lacks or the other way round.
6. Check `requirements.txt` in the MightyScape folder vs what the fork
   needs.

## Rules

- No upstream posts (not to Mario, not to the original authors).
- Never write an em-dash or en-dash. Don't lean on " - " as a joiner.
- Verify before claiming; say plainly what you did not test.
- Wrap any Inkscape run in `dbus-run-session -- inkscape ...`.
  PYTHONPATH=/usr/share/inkscape/extensions for inkex.
- Don't touch other agents' forks or the MightyScape clone.
- No `sleep` in Bash.

## Report (final message)

Per extension: Mario's real changes and their class (a/b/c), what you
ported (commit + CI link), and the mapping as JSON:

    {"folder": "apply_transformations",
     "repo": "inkscape-applytransforms", "ref": "inkscape-1.4",
     "files": {"applytransform.py": "apply_transformations.py"},
     "inx": {"applytransform.inx": "apply_transformations.inx"},
     "notes": "..."}

plus anything in MightyScape's .inx the sync must keep (extra params) and
anything David must decide.
