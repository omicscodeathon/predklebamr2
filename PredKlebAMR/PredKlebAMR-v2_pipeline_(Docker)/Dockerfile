# =========================================================================
# PredKlebAMR - Production Shiny Dockerfile with Shared C Libraries
# =========================================================================

# Use an official R base image with Shiny support
FROM rocker/shiny:latest

# Install required system C/C++ libraries (including libuv for 'fs' package)
RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libuv1-dev \
    procps \
    && rm -rf /var/lib/apt/lists/*

# Force install/recompile R packages linking against system C libraries
RUN R -e "install.packages(c('fs', 'shiny', 'bslib', 'shinyWidgets', 'processx', 'base64enc'), repos='https://cloud.r-project.org/')"

# Set working directory inside the container
WORKDIR /app

# Copy all repository files into the container's /app directory
COPY . /app

# Expose Shiny application port
EXPOSE 3838

# Launch the Shiny application on container startup
CMD ["R", "-e", "shiny::runApp('/app/app.R', host = '0.0.0.0', port = 3838)"]
