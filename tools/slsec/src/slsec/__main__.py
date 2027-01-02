"""Run as `python -m slsec` (how the pipeline runs it, without building a package)."""

import sys

from slsec.cli import main

sys.exit(main())
