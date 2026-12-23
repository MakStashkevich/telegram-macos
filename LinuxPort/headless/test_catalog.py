import tempfile
import unittest
from pathlib import Path
from loom_catalog import catalog,package

class Discovery(unittest.TestCase):
    def test_new_package_and_changes(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder)/'src'
            dest=Path(folder)/'dest'
            path=root/'packages/Future/Sources/Other/Loom/Nested/detail.new.loom'
            path.parent.mkdir(parents=True)
            path.write_text('Text("First")')
            path.with_suffix('.mock.loom').touch()
            path.with_suffix('.test.loom').touch()
            self.assertEqual(catalog(root),{'detail.new':str(path)})
            package(root,dest)
            path.write_text('Text("Second")')
            package(root,dest)
            self.assertEqual(Path(catalog(dest)['detail.new']).read_text(),path.read_text())
            duplicate=path.parent.parent/path.name
            duplicate.touch()
            with self.assertRaisesRegex(ValueError,'Ambiguous'):
                catalog(root)
            duplicate.unlink()
            path.unlink()
            with self.assertRaisesRegex(ValueError,'No Loom'):
                catalog(root)

if __name__=='__main__':unittest.main()
