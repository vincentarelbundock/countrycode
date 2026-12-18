# docker build -t countrycode-dictionary -f scripts/Dockerfile .
# docker run --rm --user "$(id -u):$(id -g)" -v "$PWD":/repo countrycode-dictionary

FROM r-base
WORKDIR /repo
CMD ["Rscript", "--vanilla", "scripts/build-dictionary.R"]
