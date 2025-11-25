# Basket Splitting Problem (BSP)

Solver for the basket splitting problem: minimize the number of delivery companies required to fulfill a customer's basket.

## Project Structure

```
lib/
├── interfeces/          # Base algorithm interface
├── models/              # Data models (DeliveryAssignment, etc.)
├── services/            # Algorithm implementations
│   ├── greedy_algo/           # Greedy algorithm
│   ├── local_search/          # Local search algorithm
│   ├── bsp_rarity_first/     # Rarity-first algorithm
│   ├── bsp_naive/exact/      # Exact branch-and-bound
│   └── bsp_metaheuristic/    # Metaheuristics (ILS, Tabu Search)
├── python_generator/    # Data generator (Python)
└── utils/               # Utilities (JSON, priority builders)
bin/
└── main.dart           # Entry point - run algorithms
```

## Setup

### Install Dart

**Linux:**
```bash
# Using apt (Debian/Ubuntu)
sudo apt-get update
sudo apt-get install dart

# Or download from https://dart.dev/get-dart
```

**Windows:**
- Download installer from [dart.dev/get-dart](https://dart.dev/get-dart)
- Run installer and follow instructions
- Or use Chocolatey: `choco install dart-sdk`

**Verify installation:**
```bash
dart --version
```

### Install Python 3.12

**Linux:**
```bash
# Using pyenv (recommended)
curl https://pyenv.run | bash
pyenv install 3.12.0
pyenv local 3.12.0

# Or using package manager
sudo apt-get install python3.12 python3.12-venv  # Debian/Ubuntu
sudo dnf install python3.12 python3.12-venv       # Fedora
```

**Windows:**
- Download Python 3.12 from [python.org/downloads](https://www.python.org/downloads/)
- Run installer, check "Add Python to PATH"
- Or use Chocolatey: `choco install python312`

**Verify installation:**
```bash
python3.12 --version  # Linux
python --version       # Windows
```

### Create Python Virtual Environment

**Linux:**
```bash
python3.12 -m venv algorithms
source algorithms/bin/activate
```

**Windows:**
```bash
python -m venv algorithms
algorithms\Scripts\activate
```

**Note:** Virtual environments are managed by Python's built-in `venv` module. See [docs.python.org/3/library/venv.html](https://docs.python.org/3/library/venv.html) for details.

### Install Dependencies

**Dart:**
```bash
dart pub get
```

**Python (with activated venv):**
```bash
cd lib/python_generator
pip install -r requirements.txt
```

**Deactivate virtual environment when done:**
```bash
deactivate
```

### Install Git LFS (for Large Files)

Some large dataset files are stored using Git LFS (Large File Storage). You need to install Git LFS to download them.

**Linux:**
```bash
# Using apt (Debian/Ubuntu)
sudo apt-get install git-lfs

# Using dnf (Fedora)
sudo dnf install git-lfs

# Or download from https://git-lfs.github.com/
```

**Windows:**
- Download installer from [git-lfs.github.com](https://git-lfs.github.com/)
- Run installer and follow instructions
- Or use Chocolatey: `choco install git-lfs`

**Initialize Git LFS:**
```bash
git lfs install
```

**Pull large files:**
```bash
git lfs pull
```

**Note:** The file `lib/python_generator/data_large_scale/caps.json` is tracked by Git LFS. Make sure Git LFS is installed and initialized before cloning the repository or pulling updates.

## Usage

### Run Algorithms

Edit `bin/main.dart` and uncomment the algorithm you want to run:

```dart
// Small dataset:
final basket = readBasket(basketPathSmall);
final companyProducts = readCompanies(capsPathSmall);
runGreedy(basket, companyProducts);
// runHeuristic(basket, companyProducts);
// runRarityFirst(basket, companyProducts);
// runExactBnB(basket, companyProducts);
// runILSAdaptive(basket, companyProducts);
// runTabuSearch(basket, companyProducts);
```

Then run:
```bash
dart run bin/main.dart
```

### Generate Test Data

Basic examples:
```bash
cd lib/python_generator
python generator.py products --count 300 --out products.json
python generator.py companies --count 100 --out companies.json
python generator.py basket --products products.json --basket-size 25 --out basket.json
python generator.py catalog --products products.json --companies companies.json --out caps.json
```

**More examples:** See `lib/python_generator/generator.py` for detailed usage examples and advanced options (distributions, overlap modes, etc.)

## Available Algorithms

- **Greedy** - Simple greedy approach
- **Heuristic** - Two-phase local search
- **Rarity-First** - Prioritizes rare products
- **Exact BnB** - Branch-and-bound exact solver
- **ILS Adaptive** - Iterated Local Search with adaptive perturbation
- **Tabu Search** - Tabu search metaheuristic


## Author

Mikhail Filatov