from pathlib import Path
import runpy
runpy.run_path(str(Path(__file__).resolve().with_name("validate_mail_v14.py")), run_name="__main__")
