# Leetcode Grinding Guilt Tracker

## Overview

The **Leetcode Grinding Guilt Tracker** is a blockchain-based accountability system built on Stacks using Clarity smart contracts. This project humorously but effectively monitors your coding practice patterns, tracking the eternal cycle of "I should practice algorithms" followed by the inevitable abandonment after solving FizzBuzz.

## Project Description

This system comprises two interconnected smart contracts designed to help developers understand and improve their algorithm practice habits through transparent, immutable tracking on the blockchain.

### Purpose

- **Monitor Practice Patterns**: Track your coding problem-solving journey with brutal honesty
- **Identify Comfort Zones**: Detect when you're stuck solving only Easy problems
- **Interview Preparation Analysis**: Measure the correlation between upcoming interviews and sudden spikes in practice activity
- **Accountability**: Use blockchain's immutability to hold yourself accountable for your learning goals

## Smart Contracts

### 1. Easy Problems Comfort Zone Detector

This contract tracks your problem-solving patterns and identifies when you're avoiding harder challenges.

**Key Features:**
- Records every problem solved with difficulty level
- Calculates comfort zone metrics (ratio of Easy vs Medium/Hard problems)
- Maintains historical records of solving patterns
- Provides warnings when you've been stuck in the "Easy only" zone for too long
- Generates statistics on problem-solving diversity

**Main Functions:**
- `record-problem-solved`: Log a completed problem with its difficulty
- `get-comfort-zone-score`: Retrieve your current comfort zone metric
- `check-difficulty-distribution`: View breakdown of problems by difficulty
- `get-total-problems-by-difficulty`: Get counts for each difficulty level

### 2. Interview Prep Last Minute Panic Index

This contract measures your interview preparation patterns and calculates a "panic index" based on activity spikes before scheduled interviews.

**Key Features:**
- Records interview dates and preparation activity
- Calculates activity spikes in the 48 hours before interviews
- Compares recent activity to 6-month baseline
- Generates a "panic index" score (0-100)
- Tracks historical panic patterns for self-improvement

**Main Functions:**
- `schedule-interview`: Register an upcoming interview date
- `record-daily-activity`: Log daily practice sessions
- `calculate-panic-index`: Get your current panic score
- `get-activity-comparison`: Compare recent vs historical activity
- `get-interview-history`: View past interviews and preparation patterns

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Testing Framework**: Vitest (TypeScript)

## Project Structure

```
Leetcode-Grinding-Guilt-Tracker/
├── contracts/
│   ├── easy-problems-comfort-zone-detector.clar
│   └── interview-prep-last-minute-panic-index.clar
├── tests/
│   ├── easy-problems-comfort-zone-detector.test.ts
│   └── interview-prep-last-minute-panic-index.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for running tests)
- Git

### Installation

1. Clone the repository:
```bash
git clone https://github.com/abdullahiibrahim64485-dot/Leetcode-Grinding-Guilt-Tracker.git
cd Leetcode-Grinding-Guilt-Tracker
```

2. Install dependencies:
```bash
npm install
```

3. Check contracts:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

## Usage

### Using the Comfort Zone Detector

```clarity
;; Record solving an Easy problem
(contract-call? .easy-problems-comfort-zone-detector record-problem-solved "two-sum" u1)

;; Check your comfort zone score
(contract-call? .easy-problems-comfort-zone-detector get-comfort-zone-score tx-sender)

;; View difficulty distribution
(contract-call? .easy-problems-comfort-zone-detector check-difficulty-distribution tx-sender)
```

### Using the Panic Index Tracker

```clarity
;; Schedule an interview
(contract-call? .interview-prep-last-minute-panic-index schedule-interview u1740000000)

;; Record daily activity (problems solved)
(contract-call? .interview-prep-last-minute-panic-index record-daily-activity u5)

;; Calculate panic index
(contract-call? .interview-prep-last-minute-panic-index calculate-panic-index tx-sender)
```

## Development

### Running Local Tests

```bash
clarinet test
```

### Deploying to Testnet

1. Configure your deployment settings in `settings/Testnet.toml`
2. Deploy using:
```bash
clarinet deploy --testnet
```

## Contract Design Philosophy

These contracts are designed with simplicity and clarity in mind:
- **No cross-contract calls**: Each contract operates independently
- **No traits**: Direct implementation for easier understanding
- **Clean data structures**: Using maps and variables for straightforward state management
- **Comprehensive error handling**: Clear error codes for all edge cases

## Use Cases

1. **Personal Development**: Track your own coding practice habits
2. **Study Groups**: Compare comfort zones and panic indices with peers
3. **Bootcamps**: Instructors can monitor student preparation patterns
4. **Interview Coaching**: Coaches can help clients develop healthier study habits

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - feel free to use this project for learning and personal development.

## Acknowledgments

Built with humor, accountability, and a deep understanding of the developer's eternal struggle with algorithm practice.

---

**Remember**: The first step to improvement is honest self-assessment. Let the blockchain hold you accountable! 🚀
