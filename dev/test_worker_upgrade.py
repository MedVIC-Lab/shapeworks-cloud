"""Offline upgrade regression checks. No Cloud credentials or services needed.

Run: python3 dev/test_worker_upgrade.py
"""
import ast
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock

ROOT = Path(__file__).resolve().parents[1]


class WorkerUpgradeTests(unittest.TestCase):
    def test_deepssm_optional_finetuning_upload(self):
        tree = ast.parse((ROOT / 'shapeworks_cloud/core/deepssm_tasks.py').read_text())
        guard = next(n for n in ast.walk(tree) if isinstance(n, ast.If)
                     and any(isinstance(child, ast.Attribute)
                             and child.attr == 'training_visualization_ft'
                             for child in ast.walk(n)))
        code = compile(ast.Module(body=[guard], type_ignores=[]), 'finetuning-upload', 'exec')
        save = Mock()
        open_file = Mock()
        scope = {
            'form_data': {'train_fine_tuning': False},
            'deepssm_result': SimpleNamespace(training_visualization_ft=SimpleNamespace(save=save)),
            'result_data': {'training': {'training_plot_ft': '/optional/chart.png'}},
            'open': open_file,
        }
        exec(code, scope)
        open_file.assert_not_called()
        save.assert_not_called()
        scope['form_data']['train_fine_tuning'] = True
        exec(code, scope)
        open_file.assert_called_once_with('/optional/chart.png', 'rb')
        save.assert_called_once_with('training_plot_ft.png', open_file.return_value)
        open_file.side_effect = FileNotFoundError
        with self.assertRaises(FileNotFoundError):
            exec(code, scope)

    def test_deepssm_prediction_progress_calls_exist(self):
        tree = ast.parse((ROOT / 'shapeworks_cloud/core/deepssm_tasks.py').read_text())
        method = next(n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == 'run_testing')
        calls = [n.attr for n in ast.walk(method) if isinstance(n, ast.Attribute)
                 and isinstance(n.value, ast.Name) and n.value.id == 'progress']
        self.assertTrue(calls)
        self.assertLessEqual(set(calls), {'update_message', 'update_percentage'})

    def test_subjects_use_supported_dataset_filter(self):
        tree = ast.parse((ROOT / 'swcc/swcc/models/project.py').read_text())
        project = next(n for n in tree.body if isinstance(n, ast.ClassDef) and n.name == 'Project')
        method = next(n for n in project.body if isinstance(n, ast.FunctionDef) and n.name == 'subjects')
        method.decorator_list = []
        method.returns = None
        calls = []
        subject = SimpleNamespace(list=lambda **kwargs: calls.append(kwargs) or iter([1, 2, 3]))
        scope = {'Subject': subject}
        module = ast.fix_missing_locations(ast.Module(body=[method], type_ignores=[]))
        exec(compile(module, 'subjects-contract', 'exec'), scope)
        dataset = object()
        self.assertEqual(list(scope['subjects'](SimpleNamespace(dataset=dataset))), [1, 2, 3])
        self.assertEqual(calls, [{'dataset': dataset}])

    def test_launcher_rejects_missing_paths(self):
        env = {key: value for key, value in os.environ.items() if not key.startswith('SW_')}
        result = subprocess.run(['bash', str(ROOT / 'dev/worker-runtime-exec.sh')],
                                env=env, capture_output=True, timeout=5)
        self.assertNotEqual(result.returncode, 0)

    def test_metadata_repair_is_narrow_and_idempotent(self):
        spec = importlib.util.spec_from_file_location('repair', ROOT / 'dev/repair-itk-wheel-metadata.py')
        repair = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(repair)
        with tempfile.TemporaryDirectory() as directory:
            info = Path(directory) / 'itk-5.4.4.post1.dist-info'
            info.mkdir()
            wheel = info / 'WHEEL'
            wheel.write_text('Tag: itk-5.4.4.post1-cp311-abi3-manylinux_2_28_x86_64\n')
            (info / 'RECORD').write_text(info.name + '/WHEEL,sha256=old,0\n')
            self.assertTrue(repair.repair(info))
            self.assertFalse(repair.repair(info))
            wheel.write_text('Tag: unexpected\n')
            with self.assertRaises(ValueError):
                repair.repair(info)


if __name__ == '__main__':
    unittest.main()
