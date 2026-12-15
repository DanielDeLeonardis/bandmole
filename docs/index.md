# Documentation Index

Start here if you want the quickest path into the plan:

1. [Roadmap](./roadmap.md) for the high-level release sequence.
2. [Product Requirements Document](./prd.md) for scope, priorities, and constraints.
3. [Requirements](./requirements.md) for the detailed feature-by-feature acceptance criteria.
4. [Architecture](./architecture.md) for system architecture, component breakdown, and runtime data flows.
5. [Architecture Recommendations](./architecture_recommendations.md) for architectural guidelines and refactoring status.
6. [Release 2 Technical Debt](./release_2_tech_debt.md) for Release 2 resolved findings and verification limits.
7. [Release 3 Technical Debt](./release_3_tech_debt.md) for the Release 3 final review, resolved fixes, and remaining technical debt.
8. [Release 4 Technical Debt](./release_4_tech_debt.md) for the Release 4 review, resolved fixes, implemented improvements, verification baseline, and remaining items.
9. [Release 5 Technical Debt](./release_5_tech_debt.md) for the Release 5 review, unified SQLite consolidation, resolved fixes, hard-coded values DB audit, and verification baseline.
10. [Release 6 Technical Debt](./release_6_tech_debt.md) for the Release 6 code review, resolved findings, and remaining final-release sign-off items.
11. [User Interface Polish](./user_interface_polish.md) for the implemented UI simplification and visual polish (dedicated top toolbar, Light/Dark mode toggle, simplified Preferences, and contextual Set Mode controls).
12. [Test Suite Review & 90% Coverage Report](./tests_review.md) for the implemented unit, widget, and integration test soundness fixes, 90% branch-coverage gate upgrade, and verified results.
13. [Platform & Responsive Layout Review](./platform_review.md) for the cross-platform implementation audit (Android, Windows, Linux, Web, macOS, iOS), phone/tablet/desktop screen-size findings, recommendations, and success criteria.
14. [Platform Review Technical Debt](./platform_review_tech_debt.md) for the post-implementation audit of remaining platform technical debt, browser/Linux/chord-diagram edge cases, cleanup items, and outstanding hardware/CI sign-off gates.
15. [Multi-Platform Release Sign-Off Checklist](./release_signoff_checklist.md) for the step-by-step verification runbook covering the 7 GitHub Actions CI jobs, Android 10+ SAF device checks, multi-browser Web verification, and macOS/iPadOS Xcode checks.

## Current Project Status

This repository implements Release 1 (Songs Panel and lyrics performance), Release 2 (Song Groups), Release 3 (ChordPro Editor on desktop, with Android SAF device write verification still open), Release 4 (Song Charts for guitar, bass guitar, and ukulele), Release 5 (MusicBrainz Metadata lookup and review), and Release 6 (Data Import and Export on desktop, with Android SAF device verification still open). The roadmap and PRD distinguish implemented work from remaining platform-expansion and verification items.

## What Each Document Is For

| Document | Purpose |
| --- | --- |
| [Roadmap](./roadmap.md) | A quick scan of release phases, milestones, and priorities. |
| [Product Requirements Document](./prd.md) | The formal product overview, scope, risks, and technical constraints. |
| [Requirements](./requirements.md) | The full feature-by-feature requirements with success criteria and edge cases. |
| [Architecture](./architecture.md) | Detailed architectural structure, state management, and component responsibilities. |
| [Architecture Recommendations](./architecture_recommendations.md) | Layered architecture recommendations and implemented refactoring roadmap. |
| [Release 1 Technical Debt](./release_1_tech_debt.md) | Historical Release 1 cross-cutting review. |
| [Release 2 Technical Debt](./release_2_tech_debt.md) | Release 2 cross-cutting implementation and verification status. |
| [Release 3 Technical Debt](./release_3_tech_debt.md) | Release 3 final review, verification baseline, and open technical debt. |
| [Release 4 Technical Debt](./release_4_tech_debt.md) | Release 4 review, resolved fixes, implemented improvements, verification baseline, and remaining items. |
| [Release 5 Technical Debt](./release_5_tech_debt.md) | Release 5 review, unified SQLite consolidation, resolved fixes, hard-coded values DB audit, and verification baseline. |
| [Release 6 Technical Debt](./release_6_tech_debt.md) | Release 6 review, resolved fixes, verification baseline, and remaining final-release sign-off items. |
| [User Interface Polish](./user_interface_polish.md) | Implemented UI simplification, top application toolbar, Light/Dark mode toggle, and contextual controls. |
| [Test Suite Review](./tests_review.md) | Implemented test soundness fixes, unified-DB integration upgrades, 90% branch-coverage gate, and verified coverage report. |
| [Platform & Responsive Review](./platform_review.md) | Cross-platform build/implementation audit (Android, Windows, Linux, Web, macOS, iOS), multi-form-factor responsive layout audit, phased recommendations, and success criteria. |
| [Platform Review Technical Debt](./platform_review_tech_debt.md) | Post-implementation platform technical debt register, recommended solutions, cleanup items, and outstanding CI/hardware sign-off gates. |
| [Multi-Platform Release Sign-Off Checklist](./release_signoff_checklist.md) | Executable verification runbook and sign-off tables for CI, physical Android 10+ SAF, Chrome/Edge/Firefox/Safari Web, and macOS/iPadOS Xcode checks. |

Last updated: 2026-12-15
