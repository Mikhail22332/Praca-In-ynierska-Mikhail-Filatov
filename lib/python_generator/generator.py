import argparse
import json
import random
import time
from pathlib import Path
from typing import Dict, List, Set, Optional, Tuple

def write_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)

def generate_products(count: int) -> List[str]:
    return [str(i) for i in range(1, count + 1)]

def generate_companies(count: int) -> List[str]:
    width = len(str(count))
    return [f"C{str(i).zfill(width)}" for i in range(1, count + 1)]

def generate_basket(all_products: List[str], basket_size: int, rnd: random.Random) -> List[str]:
    if basket_size > len(all_products):
        raise ValueError("basket_size > number of products")
    return rnd.sample(all_products, k=basket_size)

def _ensure_every_product_covered_once(
        products: List[str],
        companies: List[str],
        rnd: random.Random,
        caps: Optional[Dict[str, Set[str]]] = None,
) -> Dict[str, Set[str]]:
    # Base coverage: each product appears in at least one company
    assignment: Dict[str, Set[str]] = {c: set() for c in companies}
    
    product_to_companies: Dict[str, List[str]] = {}
    if caps is not None:
        for company, company_products in caps.items():
            if company in companies:
                for product in company_products:
                    if product not in product_to_companies:
                        product_to_companies[product] = []
                    product_to_companies[product].append(company)
    else:
        for product in products:
            product_to_companies[product] = companies[:]
    
    company_counter = {c: 0 for c in companies}
    for product in products:
        available_companies = product_to_companies.get(product, [])
        if not available_companies:
            continue
        
        best_company = min(available_companies, key=lambda c: (company_counter[c], rnd.random()))
        assignment[best_company].add(product)
        company_counter[best_company] += 1
    
    shuffled = products[:]
    rnd.shuffle(shuffled)
    for p in shuffled[: max(0, len(shuffled) // 5)]:
        old_owner = None
        for c in companies:
            if p in assignment[c]:
                old_owner = c
                break
        if old_owner is None:
            continue
        
        if caps is not None:
            available_companies = product_to_companies.get(p, [])
            if not available_companies or old_owner not in available_companies:
                continue
            new_owner = rnd.choice(available_companies)
        else:
            new_owner = rnd.choice(companies)
        
        if new_owner != old_owner:
            assignment[old_owner].remove(p)
            assignment[new_owner].add(p)
    
    return assignment

def _target_sizes_by_company(
        companies: List[str],
        products: List[str],
        exact_per_company: Optional[int],
        min_per_company: Optional[int],
        max_per_company: Optional[int],
        rnd: random.Random,
        *,
        dist_targets: Optional[Dict[str,int]] = None,
) -> Dict[str,int]:
    if exact_per_company is not None:
        return {c: exact_per_company for c in companies}
    if dist_targets:
        return {c: max(1, dist_targets.get(c, 1)) for c in companies}
    if min_per_company is not None and max_per_company is not None:
        if min_per_company < 1 or max_per_company < min_per_company:
            raise ValueError("Invalid min/max per company")
        return {c: rnd.randint(min_per_company, max_per_company) for c in companies}
    base = max(1, len(products) // max(1, len(companies)))
    return {c: base for c in companies}

def _expand_product_coverage(
        assignment: Dict[str, Set[str]],
        products: List[str],
        companies: List[str],
        rnd: random.Random,
        overlap_mode: Optional[str] = None,
        high_overlap_ratio: float = 0.7,
        exclusive_ratio: float = 0.3,
        popular_ratio: float = 0.4,
        rare_ratio: float = 0.3,
        caps: Optional[Dict[str, Set[str]]] = None,
) -> None:
    """Expands product coverage across companies based on overlap mode."""
    if overlap_mode is None:
        return
    
    shuffled_products = products[:]
    rnd.shuffle(shuffled_products)
    
    if overlap_mode == "high":
        num_high_overlap = int(len(products) * high_overlap_ratio)
        high_overlap_products = shuffled_products[:num_high_overlap]
        
        for product in high_overlap_products:
            min_companies = max(2, int(len(companies) * 0.5))
            max_companies = max(min_companies, int(len(companies) * 0.9))
            num_companies = rnd.randint(min_companies, max_companies)
            
            if caps is not None:
                available_companies = [c for c in companies 
                                    if product in caps.get(c, set())]
            else:
                available_companies = companies[:]
            
            if not available_companies:
                continue
            
            selected_companies = rnd.sample(
                available_companies, 
                k=min(num_companies, len(available_companies))
            )
            
            for company in selected_companies:
                assignment[company].add(product)
    
    elif overlap_mode == "mixed":
        num_popular = int(len(products) * popular_ratio)
        num_rare = int(len(products) * rare_ratio)
        
        popular_products = shuffled_products[:num_popular]
        rare_products = shuffled_products[num_popular:num_popular + num_rare]
        
        for product in popular_products:
            min_companies = max(2, int(len(companies) * 0.6))
            max_companies = max(min_companies, int(len(companies) * 0.9))
            num_companies = rnd.randint(min_companies, max_companies)
            
            if caps is not None:
                available_companies = [c for c in companies 
                                    if product in caps.get(c, set())]
            else:
                available_companies = companies[:]
            
            if not available_companies:
                continue
            
            selected_companies = rnd.sample(
                available_companies,
                k=min(num_companies, len(available_companies))
            )
            
            for company in selected_companies:
                assignment[company].add(product)
        
        for product in rare_products:
            num_companies = rnd.choice([1, 2])
            
            if caps is not None:
                available_companies = [c for c in companies 
                                    if product in caps.get(c, set())]
            else:
                available_companies = companies[:]
            
            if not available_companies:
                continue
            
            selected_companies = rnd.sample(
                available_companies,
                k=min(num_companies, len(available_companies))
            )
            
            for company in selected_companies:
                assignment[company].add(product)
    
    elif overlap_mode == "exclusive":
        num_exclusive = int(len(products) * exclusive_ratio)
        exclusive_products = shuffled_products[:num_exclusive]
        
        for product in exclusive_products:
            for company in companies:
                assignment[company].discard(product)
            
            if caps is not None:
                available_companies = [c for c in companies 
                                    if product in caps.get(c, set())]
            else:
                available_companies = companies[:]
            
            if not available_companies:
                if companies:
                    assignment[companies[0]].add(product)
                continue
            
            company = rnd.choice(available_companies)
            assignment[company].add(product)

def _top_up_assignment_to_targets(
        assignment: Dict[str, Set[str]],
        all_products: List[str],
        targets: Dict[str, int],
        caps: Optional[Dict[str, Set[str]]],
        rnd: random.Random,
) -> None:
    products_set = set(all_products)
    for company, current in assignment.items():
        target = max(targets.get(company, 0), len(current))
        if target <= len(current):
            continue
        allowed_pool = products_set if caps is None else (caps.get(company, set()))
        if not allowed_pool:
            continue
        need = target - len(current)
        candidates = list(allowed_pool - current)
        if len(candidates) < need:
            candidates = list(allowed_pool)
        if not candidates:
            continue
        rnd.shuffle(candidates)
        for p in candidates[:need]:
            current.add(p)

def generate_company_catalog(
        products: List[str],
        companies: List[str],
        rnd: random.Random,
        exact_per_company: Optional[int] = None,
        min_per_company: Optional[int] = None,
        max_per_company: Optional[int] = None,
        respect_caps: bool = False,
        caps: Optional[Dict[str, Set[str]]] = None,
        per_company_dist: Optional[str] = None,
        pc_mean: Optional[float] = None,
        pc_std: Optional[float] = None,
        pc_umin: Optional[int] = None,
        pc_umax: Optional[int] = None,
        overlap_mode: Optional[str] = None,
        high_overlap_ratio: float = 0.7,
        exclusive_ratio: float = 0.3,
        popular_ratio: float = 0.4,
        rare_ratio: float = 0.3,
) -> Dict[str, List[str]]:
    # Base coverage: each product appears in at least one company
    base = _ensure_every_product_covered_once(
        products, companies, rnd,
        caps=(caps if respect_caps else None)
    )
    
    if respect_caps and caps is not None:
        for company in companies:
            company_caps = caps.get(company, set())
            if company_caps:
                base[company] = base[company] & company_caps

    dist_targets = _targets_from_distribution(
        companies=companies,
        total_products=len(products),
        dist=per_company_dist,
        rnd=rnd,
        mean=pc_mean,
        std=pc_std,
        umin=pc_umin,
        umax=pc_umax,
    )

    targets = _target_sizes_by_company(
        companies, products,
        exact_per_company, min_per_company, max_per_company,
        rnd,
        dist_targets=dist_targets if dist_targets else None,
    )

    if overlap_mode:
        _expand_product_coverage(
            assignment=base,
            products=products,
            companies=companies,
            rnd=rnd,
            overlap_mode=overlap_mode,
            high_overlap_ratio=high_overlap_ratio,
            exclusive_ratio=exclusive_ratio,
            popular_ratio=popular_ratio,
            rare_ratio=rare_ratio,
            caps=(caps if respect_caps else None),
        )
    
    _top_up_assignment_to_targets(
        assignment=base,
        all_products=products,
        targets=targets,
        caps=(caps if respect_caps else None),
        rnd=rnd,
    )
    
    if not respect_caps:
        all_assigned_products = set()
        for company_products in base.values():
            all_assigned_products.update(company_products)
        uncovered = set(products) - all_assigned_products
        if uncovered:
            raise ValueError(f"Not all products covered: {len(uncovered)} products missing")

    return {c: sorted(list(s), key=lambda x: int(x)) for c, s in base.items()}


def _targets_from_distribution(
        companies: List[str],
        total_products: int,
        dist: Optional[str],
        rnd: random.Random,
        mean: Optional[float]=None,
        std: Optional[float]=None,
        umin: Optional[int]=None,
        umax: Optional[int]=None,
) -> Dict[str, int]:
    if dist is None:
        return {}
    t: Dict[str,int] = {}
    base_mean = mean if mean is not None else max(1.0, total_products / max(1, len(companies)))
    for c in companies:
        if dist == "normal":
            sigma = std if std is not None else max(1.0, base_mean * 0.3)
            val = int(round(rnd.gauss(base_mean, sigma)))
        elif dist == "uniform":
            lo = umin if umin is not None else max(1, int(base_mean // 2))
            hi = umax if umax is not None else max(int(base_mean * 3 // 2), lo + 1)
            val = rnd.randint(lo, hi)
        else:
            val = int(base_mean)
        t[c] = max(1, val)
    return t


def _draw_count_from_dist(args: argparse.Namespace, rnd: random.Random) -> int:
    if args.count_dist is None:
        return int(args.count)
    if args.count_dist == "normal":
        mu = args.mean if args.mean is not None else args.count
        sigma = args.std if args.std is not None else max(1.0, args.count * 0.1)
        val = int(round(rnd.gauss(mu, sigma)))
        return max(1, val)
    if args.count_dist == "uniform":
        umin = args.umin if args.umin is not None else max(1, args.count // 2)
        umax = args.umax if args.umax is not None else max(args.count, umin + 1)
        return rnd.randint(umin, umax)
    return int(args.count)


def parse_args() -> argparse.Namespace:
    ap = argparse.ArgumentParser(description="Data generator for products, companies, basket and catalogs")
    sub = ap.add_subparsers(dest="cmd", required=True)

    g1 = sub.add_parser("products", help="Generate products.json")
    g1.add_argument("--count", type=int, default=300)
    g1.add_argument("--out", type=Path, default=Path("products.json"))
    g1.add_argument("--seed", type=int, default=42)

    g2 = sub.add_parser("companies", help="Generate companies.json")
    g2.add_argument("--count", type=int, default=100)
    g2.add_argument("--out", type=Path, default=Path("companies.json"))
    g2.add_argument("--seed", type=int, default=42)
    g2.add_argument("--count-dist", choices=["normal","uniform"])
    g2.add_argument("--mean", type=float)
    g2.add_argument("--std", type=float)
    g2.add_argument("--umin", type=int)
    g2.add_argument("--umax", type=int)

    g3 = sub.add_parser("basket", help="Generate basket1.json")
    g3.add_argument("--products", type=Path, default=Path("products.json"))
    g3.add_argument("--basket-size", type=int, required=True)
    g3.add_argument("--out", type=Path, default=Path("basket1.json"))
    g3.add_argument("--seed", type=int, default=None, help="Random seed (default: use current time)")

    g4 = sub.add_parser("catalog", help="Generate company→products mapping (caps)")
    g4.add_argument("--products", type=Path, default=Path("products.json"))
    g4.add_argument("--companies", type=Path, default=Path("companies.json"))
    g4.add_argument("--out", type=Path, default=Path("caps.json"))
    g4.add_argument("--exact-per-company", type=int)
    g4.add_argument("--min-per-company", type=int)
    g4.add_argument("--max-per-company", type=int)
    g4.add_argument("--respect-caps", action="store_true",
                    help="Use an existing caps.json as delivery constraints while generating a new catalog")
    g4.add_argument("--caps-in", type=Path, help="Path to existing caps.json used as constraints when --respect-caps")
    g4.add_argument("--seed", type=int, default=42)
    g4.add_argument("--per-company-dist", choices=["normal","uniform"])
    g4.add_argument("--pc-mean", type=float)
    g4.add_argument("--pc-std", type=float)
    g4.add_argument("--pc-umin", type=int)
    g4.add_argument("--pc-umax", type=int)
    g4.add_argument("--overlap-mode", choices=["high", "mixed", "exclusive"],
                    help="Product overlap mode: high (many companies offer same products), "
                         "mixed (popular and rare products), exclusive (many exclusive products)")
    g4.add_argument("--high-overlap-ratio", type=float, default=0.7,
                    help="Ratio of products with high overlap (for high mode, default: 0.7)")
    g4.add_argument("--exclusive-ratio", type=float, default=0.3,
                    help="Ratio of exclusive products (for exclusive mode, default: 0.3)")
    g4.add_argument("--popular-ratio", type=float, default=0.4,
                    help="Ratio of popular products (for mixed mode, default: 0.4)")
    g4.add_argument("--rare-ratio", type=float, default=0.3,
                    help="Ratio of rare products (for mixed mode, default: 0.3)")

    return ap.parse_args()

def load_list(path: Path) -> List[str]:
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    if isinstance(data, list):
        return [str(x) for x in data]
    raise ValueError(f"{path} must contain JSON array")

def load_companies(path: Path) -> List[str]:
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    if isinstance(data, list):
        return [str(x) for x in data]
    raise ValueError(f"{path} must contain JSON array of company names")

def load_caps(path: Path) -> Dict[str, Set[str]]:
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise ValueError("caps.json must be a JSON object {company: [products]}")
    caps: Dict[str, Set[str]] = {}
    for k, v in data.items():
        if not isinstance(v, list):
            raise ValueError(f"Products for {k} must be a list")
        caps[str(k)] = set(str(x) for x in v)
    return caps

def main() -> None:
    args = parse_args()
    if args.seed is not None:
        seed = args.seed
    else:
        base_seed = int(time.time() * 1000000) % (2**31)
        if args.cmd == "basket" and hasattr(args, 'out'):
            file_hash = hash(str(args.out)) % (2**31)
            seed = (base_seed + file_hash) % (2**31)
        else:
            seed = base_seed
    rnd = random.Random(seed)

    if args.cmd == "products":
        products = generate_products(args.count)
        write_json(args.out, products)
        return

    if args.cmd == "companies":
        cnt = _draw_count_from_dist(args, rnd)
        companies = generate_companies(cnt)
        write_json(args.out, companies)
        return

    if args.cmd == "basket":
        products = load_list(args.products)
        basket = generate_basket(products, args.basket_size, rnd)
        write_json(args.out, basket)
        return

    if args.cmd == "catalog":
        products = load_list(args.products)
        companies = load_companies(args.companies)
        caps_constraints = load_caps(args.caps_in) if (args.respect_caps and args.caps_in) else None

        catalog = generate_company_catalog(
            products=products,
            companies=companies,
            rnd=rnd,
            exact_per_company=args.exact_per_company,
            min_per_company=args.min_per_company,
            max_per_company=args.max_per_company,
            respect_caps=bool(args.respect_caps and caps_constraints),
            caps=caps_constraints,
            per_company_dist=getattr(args, "per_company_dist", None),
            pc_mean=getattr(args, "pc_mean", None),
            pc_std=getattr(args, "pc_std", None),
            pc_umin=getattr(args, "pc_umin", None),
            pc_umax=getattr(args, "pc_umax", None),
            overlap_mode=getattr(args, "overlap_mode", None),
            high_overlap_ratio=getattr(args, "high_overlap_ratio", 0.7),
            exclusive_ratio=getattr(args, "exclusive_ratio", 0.3),
            popular_ratio=getattr(args, "popular_ratio", 0.4),
            rare_ratio=getattr(args, "rare_ratio", 0.3),
        )
        write_json(args.out, catalog)
        return

if __name__ == "__main__":
    main()


'''
USAGE EXAMPLES
==============

Basic Generation
----------------
# Generate products and companies
python generator.py products --count 300 --out products.json
python generator.py companies --count 100 --out companies.json

# Generate random basket with n products
python generator.py basket --products products.json --basket-size 25 --out basket1.json

Catalog Generation
------------------
# Default catalog (each company has similar volume)
python generator.py catalog --products products.json --companies companies.json --out caps.json

# Exact number of products per company
python generator.py catalog --products products.json --companies companies.json --exact-per-company 50 --out caps.json

# Range with coverage guarantee (each product appears ≥1)
python generator.py catalog --products products.json --companies companies.json --min-per-company 20 --max-per-company 60 --out caps.json

Distributions
-------------
# Company count from normal distribution
python generator.py companies --count 100 --count-dist normal --mean 120 --std 15 --out companies.json

Overlap Modes
-------------
# High overlap: most products offered by many companies
python generator.py catalog --products products.json --companies companies.json --overlap-mode high --high-overlap-ratio 0.7 --out caps.json

# Mixed: popular and rare products
python generator.py catalog --products products.json --companies companies.json --overlap-mode mixed --popular-ratio 0.4 --rare-ratio 0.3 --out caps.json

# Exclusive: many products available from single company only
python generator.py catalog --products products.json --companies companies.json --overlap-mode exclusive --exclusive-ratio 0.3 --out caps.json
'''