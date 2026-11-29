# Decision log

Short, dated entries for lasting decisions. Newest first.

## 2026-11-29: Customer reviews all code on GitHub; protected `main`
All changes reach `main` only through a GitHub pull request that the customer reviews and merges. The team works on one branch per step, opens a PR once its internal pipeline is green, and handles review comments with new commits. The team never merges, never approves, and never pushes to `main`. *Decided by the customer.*
- **Public repo:** branch protection is only enforced on public repos with GitHub Free, and public repos get unlimited free CI minutes.
- **Separate team GitHub account:** GitHub doesn't allow approving your own PR. With PRs coming from a dedicated team account (a collaborator with write access), the customer can formally approve them, and `main` can require that approval.

## 2026-11-29: Flutter instead of Expo; iOS builds on the customer's Mac
The customer rejected Expo because its cloud build service (EAS) caps free builds per month, and asked for free tooling with no usage caps. The project uses **Flutter + Dart**:
- Daily development and testing run as a Windows desktop app with hot reload.
- The customer builds and tests on iPhone personally, using their own Mac with Xcode.

There's no third-party build service. Flutter was chosen over React Native without Expo because Flutter draws its own UI, so the Windows preview closely matches what appears on iPhone, and its Windows desktop dev loop is first-class. *Supersedes the Expo decision below.*

## 2026-11-29: Fully local, no AI, deterministic outfit picks
The app runs entirely on the device with no backend and no network use at runtime. No AI or ML is used at runtime: users enter or confirm clothing attributes, and outfits come from a pure, rules-based engine whose output depends only on the wardrobe, the occasion, and the rules version. *Decided by the customer.*

## 2026-11-29: Customer-driven roadmap
The customer provides build steps one at a time. There's no pre-written backlog. Each step is planned, built, tested, and reviewed internally before it's opened as a pull request.

## 2026-11-29: ~~Expo (React Native) + TypeScript~~ (superseded)
Superseded by the Flutter decision above.
