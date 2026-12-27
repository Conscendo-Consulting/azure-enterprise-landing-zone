"""Score Azure migration candidates with six evidence-based questions."""

import json
import sys
from pathlib import Path

# Points for full evidence. A first milestone earns half.
WEIGHTS = {
    "business_value": 20,
    "technical_complexity": 20,
    "dependencies": 20,
    "operations": 15,
    "security": 15,
    "recovery": 10,
}
SHARE = {"none": 0.0, "first": 0.5, "second": 1.0}
# These two override the score. A high total cannot buy back missing evidence.
REQUIRED = {
    "security": "required controls are not verified",
    "recovery": "recovery has not been demonstrated",
}


def assess(answers):
    if set(answers) != set(WEIGHTS) or any(a not in SHARE for a in answers.values()):
        raise ValueError("Answer all six questions with none, first or second")
    # Half points round up, so 7.5 never depends on banker's rounding.
    score = int(sum(WEIGHTS[q] * SHARE[a] for q, a in answers.items()) + 0.5)
    holds = [reason for q, reason in REQUIRED.items() if answers[q] != "second"]
    if score >= 80:
        band = "Consider a first-wave rehearsal"
    elif score >= 60:
        band = "Plan a limited pilot with prerequisites"
    elif score >= 40:
        band = "Resolve gaps before scheduling a pilot"
    else:
        band = "Gather evidence and reassess"
    return {"score": score, "band": band, "holds": holds}


def main(paths):
    if len(paths) != 1:
        print("Usage: python migration/readiness.py candidates.json")
        return 2
    try:
        candidates = json.loads(Path(paths[0]).read_text())
        results = {name: assess(answers) for name, answers in candidates.items()}
        if not results:
            raise ValueError("No candidates")
    except (OSError, ValueError, TypeError, AttributeError) as error:
        print(f"BLOCKED. {error}")
        return 2
    for name, result in sorted(results.items(), key=lambda item: (bool(item[1]["holds"]), -item[1]["score"])):
        status = "HOLD: " + "; ".join(result["holds"]) if result["holds"] else result["band"]
        print(f"{result['score']:>3}  {name}  {status}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
