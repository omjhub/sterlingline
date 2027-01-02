"""A finding, and the two ways slsec reports findings: plain text and JUnit XML."""

from __future__ import annotations

from dataclasses import dataclass
from xml.etree import ElementTree as ET


@dataclass(frozen=True, order=True)
class Finding:
    rule: str  # e.g. SLS-001
    subject: str  # what the finding is about: a resource address or a role assignment
    message: str  # what is wrong and how to fix it
    severity: str = "high"

    def line(self) -> str:
        return f"{self.rule} [{self.severity}] {self.subject}: {self.message}"


def to_text(findings: list[Finding], checked: str) -> str:
    if not findings:
        return f"slsec: no findings ({checked})."
    lines = [f.line() for f in sorted(findings)]
    lines.append(f"slsec: {len(findings)} finding(s) ({checked}).")
    return "\n".join(lines)


def to_junit(findings: list[Finding], suite: str, rules: dict[str, str]) -> str:
    """One test case per rule, failed once per finding, so a pipeline's Tests tab shows
    which SterlingLine rules passed as well as which failed."""
    by_rule: dict[str, list[Finding]] = {rule: [] for rule in rules}
    for f in findings:
        by_rule.setdefault(f.rule, []).append(f)

    root = ET.Element(
        "testsuite",
        name=suite,
        tests=str(len(by_rule)),
        failures=str(sum(1 for fs in by_rule.values() if fs)),
    )
    for rule in sorted(by_rule):
        case = ET.SubElement(root, "testcase", classname=suite, name=f"{rule} {rules.get(rule, '')}".strip())
        for f in sorted(by_rule[rule]):
            failure = ET.SubElement(case, "failure", message=f"{f.subject}: {f.message}")
            failure.text = f.line()
    return ET.tostring(root, encoding="unicode", xml_declaration=True)
