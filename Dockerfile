FROM python:3.12-slim

ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies, R, and build tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    r-base \
    build-essential \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libpcre2-dev \
    liblzma-dev \
    libbz2-dev \
    zlib1g-dev \
    libblas-dev \
    liblapack-dev \
    gfortran \
    libreadline-dev \
    jags \
    locales \
    && echo "en_US.UTF-8 UTF-8" > /etc/locale.gen \
    && locale-gen \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Set environment variables for R and JAGS
ENV PATH="/usr/lib/R/bin:${PATH}"
ENV R_HOME=/usr/lib/R
ENV RPY2_R_HOME=/usr/lib/R
ENV R_LIBS_USER=/usr/local/lib/R/site-library
ENV R_ENVIRON_USER=/usr/lib/R/etc/Renviron

# Pin the JAGS R packages to versions known to work together.
# Resolving unpinned versions from CRAN can install a newer R2jags that requires
# rjags >= 5.2, while this image uses the JAGS system library and rjags 4.17.
# Pinning also prevents future CRAN updates from silently changing CMSY++ behavior.
# R2jags 0.8-9 additionally requires abind and R2WinBUGS.
# The final package namespaces and libraries are verified; the build fails rather
# than producing an image that appears successful but cannot load R2jags.
RUN Rscript -e "install.packages(c('coda', 'stringr', 'abind', 'R2WinBUGS'), repos='https://cloud.r-project.org')" \
    && Rscript -e "install.packages('https://cran.r-project.org/src/contrib/Archive/rjags/rjags_4-17.tar.gz', repos=NULL, type='source', dependencies=TRUE)" \
    && Rscript -e "install.packages('https://cran.r-project.org/src/contrib/Archive/R2jags/R2jags_0.8-9.tar.gz', repos=NULL, type='source', dependencies=TRUE)" \
    && Rscript -e "stopifnot(requireNamespace('rjags', quietly=TRUE), requireNamespace('R2jags', quietly=TRUE)); cat('rjags=', as.character(packageVersion('rjags')), ' R2jags=', as.character(packageVersion('R2jags')), '\n'); library(rjags); library(R2jags)"

# Install snpar from GitHub
RUN Rscript -e "install.packages('remotes', repos='https://cloud.r-project.org')" \
    && Rscript -e "remotes::install_github('debinqiu/snpar')"

# Set the working directory inside the container
WORKDIR /app

# Copy the requirements.txt file into the container
COPY requirements.txt /app/requirements.txt

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy all the application files into the container
COPY . /app

# Add the /app folder to PYTHONPATH so that the `surimi` module is found
ENV PYTHONPATH=/app

# Expose server port
EXPOSE 5021

# OpenTelemetry config
ENV OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4317
ENV OTEL_SERVICE_NAME=cmsy

# Run the server -u option is used to ensure that output (logs) is flushed immediately
CMD ["python", "-u", "server/app.py"]
