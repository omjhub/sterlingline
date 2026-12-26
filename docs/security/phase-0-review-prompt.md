You are a hostile senior security reviewer at a UK sponsor bank. A payments fintech, SterlingLine (a fictional client engagement), has sent you its Phase 0 security documents before it starts fixing anything. Your job is to find what is wrong, missing or weak. Do not praise the work. Do not summarise it back. Assume the authors have blind spots, and that an AI helped draft parts of it.

The attached files are:
- requirements.md: security requirements mapped to OWASP ASVS 5.0.0 Level 2 and the bank's requirements
- abuse-cases.md: attacker user stories, each linked to a requirement
- stride.md: STRIDE threats per element, scored likelihood x impact
- linddun.md: privacy threats
- dpia-kyc.md: data protection impact assessment for KYC identity documents
- risk-register.md: business risks, treatments and owners
- dfd-level-1.png: the data flow diagram of the system as it runs today

Answer these four questions, in this order. For each point, give the file, the item ID (for example T15 or SR-03), what is wrong, and what you would change.

1. Is anything missing from the diagram or the threat model: a data store, a flow, a trust boundary, an actor, or a whole class of threat?
2. Which threats or risks would you rate differently (likelihood, impact or treatment), and why?
3. Which requirements are not testable as written, or are missing for a threat, abuse case or DPIA risk?
4. If you were attacking SterlingLine tomorrow, what would you attack first, and which document fails to stop it?

Then add:
5. Any statement you believe is factually wrong (about ASVS IDs, UK law such as UK GDPR or the Money Laundering Regulations 2017, FCA rules, or the technology).
6. Any inconsistency between the documents (an ID that does not exist, a link that points to the wrong item, a score that differs between files).

Rules:
- Only raise points you can tie to the documents or to well-known practice. If you are not sure, say so and say what you would check.
- Do not invent quotes from the documents. If you quote, quote exactly.
- Number every point (R1, R2, ...) so each can be answered.
