.PHONY: help website serve reference dictionary check-legacy fuzz-legacy \
	r-document r-check r-install r-test r-build r-lint \
	py-install py-test py-lint py-coverage py-build py-publish

help:  ## Display this help screen
	@echo -e "\033[1mAvailable commands:\033[0m\n"
	@grep -E '^[a-z.A-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}' | sort

dictionary: ## rebuild R and Python dictionaries from local sources using base R
	Rscript --vanilla scripts/build-dictionary.R
	@if git cat-file -e HEAD:r/data/codelist.rda 2>/dev/null; then Rscript --vanilla scripts/audit-dictionary.R; fi

check-legacy: ## Check public data and exact conversions against pre-directed mappings
	python3 r/regression/run.py

fuzz-legacy: ## Compare legacy conversions with GitHub main (set FUZZ_ARGS for options)
	python3 sandbox/fuzz/run.py $(FUZZ_ARGS)

r-document:  ## generate R package documentation
	Rscript -e "devtools::document('r')"

r-check: r-document ## check the R package
	Rscript -e "devtools::check('r')"

r-install: r-document  ## install the R package
	Rscript -e "devtools::install('r', dependencies = TRUE)"

r-test: r-install ## run the R test suite
	Rscript -e "library(countrycode);devtools::test('r')"

r-build: ## build the R package with the root README
	@set -eu; cp README.md r/README.md; trap 'rm -f r/README.md' EXIT INT TERM; R CMD build r

r-lint: ## format and lint all R code
	air format .
	jarl check .

reference: ## generate Typst reference pages from r/man/*.Rd and python/countrycode
	Rscript scripts/build-reference.R

website: r-install reference ## install R and build the Calepin website into docs/
	calepin compile docs-src docs
	touch docs/.nojekyll

serve: ## rebuild the website on change and serve it locally
	calepin watch docs-src docs --serve --open

py-install: ## install the Python package in its uv environment
	cd python && uv pip install .

py-test: py-install ## run the Python test suite
	cd python && uv run --all-extras pytest

py-lint: ## lint and check formatting for the Python package
	cd python && uv run --all-extras ruff check countrycode tests
	cd python && uv run --all-extras ruff format --check countrycode tests

py-coverage: py-install ## run Python tests with coverage
	cd python && uv run --all-extras pytest --cov=countrycode --cov-report=term-missing --cov-report=html tests

py-build: ## build the Python package with the root README
	@set -eu; cp README.md python/README.md; trap 'rm -f python/README.md' EXIT INT TERM; (cd python && uv build)

py-publish: py-build ## publish the Python package
	cd python && uv publish
