#!/usr/bin/env python3
"""Isolated unit tests for scripts/claim-check.py grouped Feature directory layout."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

SCRIPT = Path(__file__).resolve().parents[1] / 'claim-check.py'


def run(cmd, cwd=None, check=True):
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if check and p.returncode != 0:
        raise AssertionError(f'command failed ({p.returncode}): {cmd}\nstdout={p.stdout}\nstderr={p.stderr}')
    return p


def git(repo, *args):
    return run(['git', '-C', str(repo), *args]).stdout.strip()


def task_md(fid, tid, status='READY', owner='', deps='无'):
    return (
        f'# {tid} 示例任务\n\n'
        '## 1. 基本信息\n\n'
        f'- **Task ID**: {tid}\n'
        f'- **Feature**: {fid}\n'
        '- **Repository**: backend-user\n'
        f'- **Status**: {status}\n'
        f'- **Owner**: {owner}\n'
        f'- **Depends On**: {deps}\n'
        '- **Last Updated**: 2026-12-22 10:00\n\n'
        '## 2. 任务描述\n\n'
        '- 示例\n'
    )


def session_md(fid, tid, sid, executor, status='ACTIVE'):
    return (
        f'# {sid}\n\n'
        '## 1. 基本信息\n\n'
        f'- **Session ID**: {sid}\n'
        f'- **Feature**: {fid}\n'
        f'- **Current Task**: {tid}\n'
        f'- **Owner（执行环境）**: {executor}\n'
        f'- **Status**: {status}\n'
        '- **Started**: 2026-12-22 10:05\n'
        '- **Last Updated**: 2026-12-22 10:05\n\n'
        '## 2. 启动检查\n\n'
        '- [x] 完成\n'
    )


def init_docs_repo(tmp: Path, feature_rel: str, fid='FEATURE-001', tid='TASK-001',
                   extra_files=None):
    remote = tmp / 'remote.git'
    docs = tmp / 'docs'
    run(['git', 'init', '--bare', '--initial-branch=main', str(remote)])
    run(['git', 'clone', str(remote), str(docs)])
    git(docs, 'config', 'user.name', 'Test User')
    git(docs, 'config', 'user.email', 'test@example.com')

    tpath = docs / feature_rel / 'tasks' / f'{tid}.md'
    tpath.parent.mkdir(parents=True, exist_ok=True)
    tpath.write_text(task_md(fid, tid), encoding='utf-8')
    if extra_files:
        for rel, content in extra_files.items():
            fp = docs / rel
            fp.parent.mkdir(parents=True, exist_ok=True)
            fp.write_text(content, encoding='utf-8')
    git(docs, 'add', '.')
    git(docs, 'commit', '-m', f'docs({fid}): init feature')
    git(docs, 'push', '-u', 'origin', 'main')
    return docs, git(docs, 'rev-parse', 'HEAD')


def invoke(*args):
    p = run([sys.executable, str(SCRIPT), *args], check=False)
    data = json.loads(p.stdout)
    return p.returncode, data


def test_grouped_full_lifecycle():
    with tempfile.TemporaryDirectory() as td:
        frel = 'features/billing/s3/FEATURE-001-closeout'
        docs, base = init_docs_repo(
            Path(td),
            frel,
            extra_files={
                f'{frel}/tasks/TASK-000.md': task_md('FEATURE-001', 'TASK-000', status='DONE'),
                f'{frel}/tasks/TASK-001.md': task_md('FEATURE-001', 'TASK-001', status='READY', deps='TASK-000'),
                f'{frel}/progress.md': '# progress\n',
            },
        )
        sid = 'SESSION-20261222-001'
        exec_id = 'ClaudeCode@WSL-1'
        common = [
            '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', sid,
            '--executor', exec_id, '--expected-owner', '',
        ]

        rc, out = invoke('preflight', *common)
        assert rc == 0 and out['status'] == 'PASS', out
        assert out['feature_dir'] == frel, out
        assert out['write_permission'] is False, out

        # Create candidate claim commit with authorized extra record
        (docs / frel / 'tasks' / 'TASK-001.md').write_text(
            task_md('FEATURE-001', 'TASK-001', status='IN_PROGRESS', owner=sid, deps='TASK-000'),
            encoding='utf-8',
        )
        spath = docs / frel / 'sessions' / f'{sid}.md'
        spath.parent.mkdir(parents=True, exist_ok=True)
        spath.write_text(session_md('FEATURE-001', 'TASK-001', sid, exec_id), encoding='utf-8')
        (docs / frel / 'progress.md').write_text('# progress\n- claimed\n', encoding='utf-8')

        git(docs, 'add', f'{frel}/tasks/TASK-001.md', f'{frel}/sessions/{sid}.md', f'{frel}/progress.md')
        git(docs, 'commit', '-m', f'docs(FEATURE-001): claim TASK-001 {sid}')
        claim = git(docs, 'rev-parse', 'HEAD')

        rc, out = invoke('candidate', *common, '--base', base, '--claim', claim,
                         '--record', f'{frel}/progress.md')
        assert rc == 0 and out['status'] == 'PASS', out
        assert out['feature_dir'] == frel, out

        git(docs, 'push', 'origin', f'{claim}:refs/heads/main')

        rc, out = invoke('verify', *common, '--record', f'{frel}/progress.md')
        assert rc == 0 and out['status'] == 'PASS', out
        assert out['claim_SHA'] == claim and out['base_SHA'] == base, out
        assert out['feature_dir'] == frel, out


def test_top_level_slug_allowed():
    with tempfile.TemporaryDirectory() as td:
        frel = 'features/FEATURE-002-standalone'
        docs, _ = init_docs_repo(Path(td), frel, fid='FEATURE-002')
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-002', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 0 and out['status'] == 'PASS' and out['feature_dir'] == frel, out


def test_bare_feature_id_without_slug_rejected():
    with tempfile.TemporaryDirectory() as td:
        docs, _ = init_docs_repo(Path(td), 'features/FEATURE-001')
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 1 and out['status'] == 'FAIL', out
        assert 'bare Feature directory without slug rejected' in out['reason'], out


def test_duplicate_feature_id_across_groups_rejected():
    with tempfile.TemporaryDirectory() as td:
        frel1 = 'features/billing/s3/FEATURE-001-closeout'
        frel2 = 'features/portal/FEATURE-001-dup'
        docs, _ = init_docs_repo(
            Path(td),
            frel1,
            extra_files={f'{frel2}/requirement.md': '# dup\n'},
        )
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 1 and out['status'] == 'FAIL', out
        assert 'duplicate Feature ID' in out['reason'], out


def test_unrecognized_session_path_rejected():
    with tempfile.TemporaryDirectory() as td:
        frel = 'features/billing/s3/FEATURE-001-closeout'
        docs, _ = init_docs_repo(
            Path(td),
            frel,
            extra_files={
                f'{frel}/sessions/not-a-session-id.md': '# bad\n',
            },
        )
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 1 and out['status'] == 'FAIL', out
        assert 'unrecognized Session record path' in out['reason'], out


def test_product_wide_session_id_uniqueness_across_groups():
    with tempfile.TemporaryDirectory() as td:
        frel1 = 'features/billing/s3/FEATURE-001-closeout'
        frel2 = 'features/billing/s4/FEATURE-002-rag'
        docs, _ = init_docs_repo(
            Path(td),
            frel1,
            extra_files={
                f'{frel2}/sessions/SESSION-20261222-001.md':
                    session_md('FEATURE-002', 'TASK-001', 'SESSION-20261222-001', 'X', status='CLOSED'),
            },
        )
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 1 and out['status'] == 'FAIL', out
        assert 'already exists anywhere in product' in out['reason'], out


def test_topic_level_plan_and_design_coexist_with_features():
    with tempfile.TemporaryDirectory() as td:
        frel = 'features/goodday/s1/FEATURE-001-mvp'
        docs, _ = init_docs_repo(
            Path(td),
            frel,
            extra_files={
                'features/goodday/plan.md': '# Goodday overall plan\n',
                'features/goodday/design.md': '# Goodday overall design\n',
                'features/goodday/adr/ADR-001.md': '# ADR-001\n',
                'features/goodday/s1/README.md': '# Stage 1\n',
            },
        )
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 0 and out['status'] == 'PASS' and out['feature_dir'] == frel, out


def test_reserved_segment_outside_feature_rejected():
    with tempfile.TemporaryDirectory() as td:
        frel = 'features/goodday/s1/FEATURE-001-mvp'
        docs, _ = init_docs_repo(
            Path(td),
            frel,
            extra_files={
                'features/goodday/tasks/stray.md': '# stray reserved dir\n',
            },
        )
        rc, out = invoke(
            'preflight', '--docs', str(docs), '--remote', 'origin', '--branch', 'main',
            '--feature', 'FEATURE-001', '--task', 'TASK-001', '--session', 'SESSION-20261222-001',
            '--executor', 'ClaudeCode@WSL-1', '--expected-owner', '',
        )
        assert rc == 1 and out['status'] == 'FAIL', out
        assert 'invalid Feature group path segment' in out['reason'], out


if __name__ == '__main__':
    tests = [
        test_grouped_full_lifecycle,
        test_top_level_slug_allowed,
        test_bare_feature_id_without_slug_rejected,
        test_duplicate_feature_id_across_groups_rejected,
        test_unrecognized_session_path_rejected,
        test_product_wide_session_id_uniqueness_across_groups,
        test_topic_level_plan_and_design_coexist_with_features,
        test_reserved_segment_outside_feature_rejected,
    ]
    for fn in tests:
        fn()
        print(f'PASS: {fn.__name__}')
    print(f'ALL {len(tests)} claim-check tests passed.')
