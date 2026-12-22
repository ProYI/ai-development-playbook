#!/usr/bin/env python3
"""Read-only Git/identity checks used by Start/Resume (task-management T-17).
No claim, commit, push, checkout, lifecycle transition, or exception authorization.
Git fetch may download objects/update FETCH_HEAD. PASS is mechanical evidence,
not permission: Skill must independently pass the route-specific lifecycle gates.
"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys


class Stop(Exception):
    def __init__(self, status, reason):
        self.status, self.reason = status, reason


def reject(reason, status='FAIL'):
    raise Stop(status, reason)


def command(repo, *args, remote=False):
    env = os.environ.copy()
    env['GIT_TERMINAL_PROMPT'] = '0'
    env['GIT_OPTIONAL_LOCKS'] = '0'  # status must not refresh/write the user's index cache
    for key in list(env):
        if key.startswith('GIT_TRACE') or key == 'GIT_CURL_VERBOSE':
            env.pop(key)
    try:
        result = subprocess.run(['git', '-C', str(repo), *args], env=env,
                                capture_output=True, text=True, timeout=60)
    except FileNotFoundError:
        reject('git unavailable', 'BLOCKED')
    except (OSError, subprocess.TimeoutExpired):
        reject('Git operation unavailable or timed out', 'UNKNOWN' if remote else 'BLOCKED')
    if result.returncode:
        # Do not echo transport stderr: remote config may contain credentials.
        reject('Git remote observation failed' if remote else 'Git object/operation invalid',
               'UNKNOWN' if remote else 'FAIL')
    return result.stdout.rstrip('\n')


def full_sha(value):
    if not re.fullmatch(r'[0-9a-f]{40}', value):
        reject('full lowercase SHA-1 required; no HEAD/ref/short SHA fallback')
    return value


def repo_root(value):
    path = Path(value).absolute()
    for p in [path, *path.parents]:
        if p.is_symlink():
            reject('repository path through symlink rejected')
    if not path.is_dir():
        reject('repository directory missing', 'BLOCKED')
    root = Path(command(path, 'rev-parse', '--show-toplevel')).resolve()
    if path.resolve() != root:
        reject('explicit repository root required')
    if command(path, 'rev-parse', '--show-object-format') != 'sha1':
        reject('only SHA-1 repositories supported')
    return root


def branch_check(repo, branch):
    if branch.startswith('-') or not branch:
        reject('invalid branch')
    command(repo, 'check-ref-format', 'refs/heads/' + branch)


def clean(repo):
    if command(repo, 'status', '--porcelain=v1', '--untracked-files=all'):
        reject('dirty worktree/index/untracked files; preserve existing changes')


def basic(repo, sha, path, keys):
    entry = command(repo, 'ls-tree', sha, '--', path)
    rows = entry.splitlines()
    if len(rows) != 1 or not rows[0].startswith(('100644 blob ', '100755 blob ')):
        reject('required record missing, ambiguous, or non-regular: ' + path)
    text = command(repo, 'show', sha + ':' + path)
    sections = list(re.finditer(r'^## 1\. 基本信息[^\n]*\n(.*?)^## 2\.', text, re.M | re.S))
    if len(sections) != 1:
        reject('formal basic-information section missing/ambiguous: ' + path)
    fields = {}
    for key, value in re.findall(r'^- \*\*([^*]+)\*\*:[ \t]*([^\n]*)$', sections[0][1], re.M):
        if key in fields:
            reject('duplicate basic-information field: ' + key)
        fields[key] = value.strip()
    if any(key not in fields for key in keys):
        reject('required basic-information field missing: ' + path)
    return fields


RESERVED_SEGMENTS = {'tasks', 'sessions', 'reviews', 'contracts'}
GROUP_SEGMENT_RE = re.compile(r'[A-Za-z0-9][A-Za-z0-9._-]*')
FEATURE_DIR_SEGMENT_RE = re.compile(r'(FEATURE-[0-9]{3})-[A-Za-z0-9][A-Za-z0-9._-]*')


def parse_feature_dir_from_relpath(path):
    """Extract (feature_id, feature_dir) from a repo-relative path under features/.
    Required layout: features/[<group>/...]FEATURE-NNN-<slug>/...
    No backward compatibility for bare features/FEATURE-NNN/ without slug.
    """
    parts = path.split('/')
    if len(parts) < 3 or parts[0] != 'features':
        return None
    feature_idx = None
    feature_id = None
    for idx in range(1, len(parts) - 1):
        seg = parts[idx]
        m = FEATURE_DIR_SEGMENT_RE.fullmatch(seg)
        if m:
            if feature_idx is not None:
                reject('nested Feature directory rejected: ' + path)
            feature_idx = idx
            feature_id = m.group(1)
        elif feature_idx is None:
            if re.fullmatch(r'FEATURE-[0-9]{3}', seg):
                reject('bare Feature directory without slug rejected (expected FEATURE-NNN-<slug>): ' + path)
            if (seg in RESERVED_SEGMENTS or seg.startswith('FEATURE-')
                    or not GROUP_SEGMENT_RE.fullmatch(seg)):
                reject('invalid Feature group path segment: ' + path)
    if feature_idx is None:
        return None
    return feature_id, '/'.join(parts[:feature_idx + 1])


def discover_feature_dirs(repo, sha):
    paths = command(repo, 'ls-tree', '-r', '--name-only', sha, '--', 'features').splitlines()
    mapping = {}
    for path in paths:
        parsed = parse_feature_dir_from_relpath(path)
        if not parsed:
            continue
        fid, fdir = parsed
        if fid in mapping and mapping[fid] != fdir:
            reject('duplicate Feature ID across directories: ' + fid)
        mapping[fid] = fdir
    return mapping, paths


def resolve_feature_dir(repo, sha, feature):
    mapping, _ = discover_feature_dirs(repo, sha)
    if feature not in mapping:
        reject('Feature directory missing or missing required slug (expected features/[<group>/...]FEATURE-NNN-<slug>/): ' + feature)
    return mapping[feature]


def task(repo, sha, feature, fdir, tid):
    path = f'{fdir}/tasks/{tid}.md'
    row = basic(repo, sha, path, ['Task ID', 'Feature', 'Repository', 'Status',
                                'Owner', 'Depends On', 'Last Updated'])
    if row['Task ID'] != tid or row['Feature'] != feature:
        reject('Task identity/path binding mismatch')
    if row['Status'] not in ['READY', 'IN_PROGRESS', 'BLOCKED']:
        reject('Task status is not claimable/executable')
    if not row['Repository'] or not row['Last Updated'] or not row['Depends On']:
        reject('Task metadata incomplete')
    return row


def sessions(repo, sha):
    mapping, paths = discover_feature_dirs(repo, sha)
    result = {}
    for path in paths:
        if '/sessions/' not in path or not path.endswith('.md'):
            continue
        parsed = parse_feature_dir_from_relpath(path)
        if not parsed:
            reject('unrecognized Session record path; cannot establish product-wide uniqueness')
        feature, fdir = parsed
        if mapping.get(feature) != fdir:
            reject('Session Feature directory conflict; cannot establish product-wide uniqueness')
        prefix = fdir + '/sessions/'
        if not path.startswith(prefix):
            reject('unrecognized Session record path; cannot establish product-wide uniqueness')
        tail = path[len(prefix):]
        match = re.fullmatch(r'(SESSION-[0-9]{8}-[0-9]{3})\.md', tail)
        if not match:
            reject('unrecognized Session record path; cannot establish product-wide uniqueness')
        sid = match.group(1)
        row = basic(repo, sha, path, ['Session ID', 'Feature', 'Current Task',
                    'Owner（执行环境）', 'Status', 'Started', 'Last Updated'])
        if row['Session ID'] != sid or row['Feature'] != feature or sid in result:
            reject('Session identity mismatch or duplicate product-wide Session ID')
        if not re.fullmatch(r'TASK-[0-9]{3}', row['Current Task']):
            reject('Session Current Task invalid')
        if row['Status'] not in ['ACTIVE', 'PAUSED', 'BLOCKED', 'TRANSFERRED', 'CLOSED']:
            reject('Session status unknown')
        if not row['Owner（执行环境）'] or not row['Started'] or not row['Last Updated']:
            reject('Session execution identity/timestamps incomplete')
        result[sid] = row
    return result


def base_check(a, repo, base):
    fdir = resolve_feature_dir(repo, base, a.feature)
    row = task(repo, base, a.feature, fdir, a.task)
    if row['Owner'] != a.expected_owner:
        reject('base Task Owner differs from independently checked expected Owner')
    all_sessions = sessions(repo, base)
    if a.session in all_sessions:
        reject('new Session ID already exists anywhere in product')
    for prior in all_sessions.values():
        if (prior['Feature'] == a.feature and prior['Current Task'] == a.task and
                prior['Status'] in ['ACTIVE', 'PAUSED', 'BLOCKED']):
            reject('prior nonterminal Session conflicts with new claim')
    # Dependency satisfaction is deterministic where IDs are explicitly listed.
    deps = row['Depends On']
    if deps != '无':
        ids = re.findall(r'TASK-[0-9]{3}', deps)
        remainder = re.sub(r'TASK-[0-9]{3}', '', deps)
        if not ids or len(ids) != len(set(ids)) or re.search(r'[^\s,，、;；\[\]]', remainder):
            reject('dependency list ambiguous; cannot treat it as satisfied')
        for dep in ids:
            d = basic(repo, base, f'{fdir}/tasks/{dep}.md',
                      ['Task ID', 'Feature', 'Status'])
            if d['Task ID'] != dep or d['Feature'] != a.feature or d['Status'] != 'DONE':
                reject('dependency not DONE or identity mismatch')
    return row, fdir


def candidate_check(a, repo, base):
    claim = full_sha(a.claim)
    if command(repo, 'cat-file', '-t', claim) != 'commit':
        reject('claim is not a commit')
    parents = command(repo, 'show', '-s', '--format=%P', claim).split()
    if parents != [base]:
        reject('claim must have exactly the observed base as sole parent')
    message = command(repo, 'show', '-s', '--format=%s', claim)
    if message != f'docs({a.feature}): claim {a.task} {a.session}':
        reject('claim message identity mismatch')
    before, fdir = base_check(a, repo, base)
    claim_fdir = resolve_feature_dir(repo, claim, a.feature)
    if claim_fdir != fdir:
        reject('claim changed Feature directory path')
    tp = f'{fdir}/tasks/{a.task}.md'
    sp = f'{fdir}/sessions/{a.session}.md'
    allowed_extra = {f'{fdir}/{name}.md' for name in ['handoff', 'decisions', 'progress']}
    if len(a.record) != len(set(a.record)) or not set(a.record) <= allowed_extra:
        reject('claim record allowlist invalid/duplicate; no other Session or arbitrary paths')
    expected = {tp, sp, *a.record}
    changed = command(repo, 'diff-tree', '--no-commit-id', '--name-only', '-r', claim).splitlines()
    if len(changed) != len(set(changed)) or set(changed) != expected:
        reject('claim changed file set differs from precise authorized record list')
    after = task(repo, claim, a.feature, fdir, a.task)
    expected_state = 'IN_PROGRESS' if before['Status'] == 'READY' else before['Status']
    if after['Owner'] != a.session or after['Status'] != expected_state:
        reject('candidate Task Owner/status mismatch')
    if after['Repository'] != before['Repository'] or after['Depends On'] != before['Depends On']:
        reject('candidate silently changed Repository/dependencies')
    all_sessions = sessions(repo, claim)
    s = all_sessions.get(a.session, {})
    if (s.get('Feature') != a.feature or s.get('Current Task') != a.task or
            s.get('Status') != 'ACTIVE' or s.get('Owner（执行环境）') != a.executor):
        reject('candidate Session identity/execution environment mismatch')
    return claim, sorted(expected), fdir


def fresh(a, repo):
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]*', a.remote):
        reject('explicit configured remote name required, not a URL/option')
    if a.remote not in command(repo, 'remote').splitlines():
        reject('specified remote not configured', 'BLOCKED')
    branch_check(repo, a.branch)
    command(repo, 'fetch', '--no-tags', '--no-recurse-submodules', a.remote,
            'refs/heads/' + a.branch, remote=True)
    tip = full_sha(command(repo, 'rev-parse', '--verify', 'FETCH_HEAD'))
    listing = command(repo, 'ls-remote', '--heads', a.remote, 'refs/heads/' + a.branch, remote=True).splitlines()
    if len(listing) != 1 or listing[0].split() != [tip, 'refs/heads/' + a.branch]:
        reject('fresh fetch/remote tip observation disagree or branch missing', 'UNKNOWN')
    return tip


def check(a):
    for label, value, pattern in [('Feature', a.feature, r'FEATURE-[0-9]{3}'),
            ('Task', a.task, r'TASK-[0-9]{3}'), ('Session', a.session, r'SESSION-[0-9]{8}-[0-9]{3}')]:
        if not re.fullmatch(pattern, value):
            reject(label + ' ID invalid')
    if not a.executor.strip() or any(c in a.executor for c in ['\n', '\r', '\0']):
        reject('explicit distinct execution environment required')
    repo = repo_root(a.docs)
    if a.mode in ['preflight', 'candidate']:
        clean(repo)
        if command(repo, 'symbolic-ref', '--quiet', '--short', 'HEAD') != a.branch:
            reject('local docs branch mismatch; no automatic switch')
    for path, branch, sha in a.code_repo:
        code = repo_root(path); branch_check(code, branch); full_sha(sha); clean(code)
        if (command(code, 'symbolic-ref', '--quiet', '--short', 'HEAD') != branch or
                command(code, 'rev-parse', 'HEAD') != sha):
            reject('code branch/SHA mismatch')
    tip = fresh(a, repo)
    files = []
    if a.mode == 'preflight':
        if command(repo, 'rev-parse', 'HEAD') != tip:
            reject('docs HEAD is not the freshly observed authority tip')
        _, fdir = base_check(a, repo, tip)
        base, claim = tip, None
    else:
        if a.mode == 'verify':
            subject = f'docs({a.feature}): claim {a.task} {a.session}'
            history = command(repo, 'log', tip, '--format=%H%x09%s', '--fixed-strings', '--grep=' + subject)
            candidates = [line.split('\t', 1)[0] for line in history.splitlines()
                          if '\t' in line and line.split('\t', 1)[1] == subject]
            if len(candidates) != 1:
                reject('claim subject does not uniquely locate one real commit; no HEAD fallback')
            located = full_sha(candidates[0])
            if a.claim and full_sha(a.claim) != located:
                reject('explicit claim SHA differs from unique independent location')
            a.claim = located
            parents = command(repo, 'show', '-s', '--format=%P', located).split()
            if len(parents) != 1:
                reject('located claim has no unique base parent')
            if a.base and full_sha(a.base) != parents[0]:
                reject('explicit base differs from real claim parent')
            a.base = parents[0]
        base = full_sha(a.base)
        claim, files, fdir = candidate_check(a, repo, base)
        if a.mode == 'candidate':
            if tip != base or command(repo, 'rev-parse', 'HEAD') != claim:
                reject('authority base changed or local HEAD is not exact candidate')
        else:
            # Explicit 0/1 ancestry handling; missing objects/errors never mean contained.
            ancestry_env = os.environ.copy()
            ancestry_env['GIT_OPTIONAL_LOCKS'] = '0'
            for key in list(ancestry_env):
                if key.startswith('GIT_TRACE') or key == 'GIT_CURL_VERBOSE':
                    ancestry_env.pop(key)
            p = subprocess.run(['git', '-C', str(repo), 'merge-base', '--is-ancestor', claim, tip],
                               env=ancestry_env, capture_output=True, timeout=30)
            if p.returncode != 0:
                reject('claim not contained in current authority tip' if p.returncode == 1
                       else 'ancestry cannot be established', 'FAIL' if p.returncode == 1 else 'UNKNOWN')
            tip_fdir = resolve_feature_dir(repo, tip, a.feature)
            if tip_fdir != fdir:
                reject('Feature directory changed after claim')
            current = task(repo, tip, a.feature, tip_fdir, a.task)
            s = sessions(repo, tip)
            own = s.get(a.session, {})
            if (current['Owner'] != a.session or own.get('Status') != 'ACTIVE' or
                    own.get('Feature') != a.feature or own.get('Current Task') != a.task or
                    own.get('Owner（执行环境）') != a.executor):
                reject('latest Task/Session/execution environment no longer matches claim')
            for sid, row in s.items():
                if (sid != a.session and row['Feature'] == a.feature and row['Current Task'] == a.task
                        and row['Status'] in ['ACTIVE', 'PAUSED', 'BLOCKED']):
                    reject('latest records have another nonterminal Session for same Task')
    return {'status': 'PASS', 'mode': a.mode, 'base_SHA': base, 'claim_SHA': claim,
        'observed_tip': tip, 'remote': a.remote, 'branch': a.branch,
        'feature': a.feature, 'feature_dir': fdir, 'task': a.task, 'session': a.session, 'executor': a.executor,
        'claim_files': files, 'lifecycle_check': 'NOT RUN BY THIS SCRIPT',
        'write_permission': False, 'permission_note': 'Skill must pass all route-specific rules and action authorization; this is mechanical evidence only'}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('mode', choices=['preflight', 'candidate', 'verify'])
    for name in ['docs', 'remote', 'branch', 'feature', 'task', 'session', 'executor', 'expected-owner']:
        p.add_argument('--' + name, required=True)
    p.add_argument('--base'); p.add_argument('--claim')
    p.add_argument('--record', action='append', default=[], help='additional precisely authorized Feature handoff/decisions/progress path')
    p.add_argument('--code-repo', action='append', nargs=3, default=[], metavar=('ROOT', 'BRANCH', 'FULL_SHA'))
    a = p.parse_args()
    if a.mode == 'candidate' and (not a.base or not a.claim):
        p.error('--base and --claim required; no fallback')
    try:
        result = check(a); code = 0
    except Stop as e:
        result = {'status': e.status, 'reason': e.reason, 'write_permission': False,
                  'lifecycle_check': 'NOT RUN BY THIS SCRIPT'}
        code = 1 if e.status == 'FAIL' else 2
    except (OSError, UnicodeError, subprocess.TimeoutExpired):
        result = {'status': 'UNKNOWN', 'reason': 'records/operation unavailable', 'write_permission': False}
        code = 2
    print(json.dumps(result, ensure_ascii=False))
    return code


if __name__ == '__main__':
    sys.exit(main())
