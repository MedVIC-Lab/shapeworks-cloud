FROM python:3.8-slim
# Install system librarires for Python packages:
# * psycopg2
RUN apt-get update && \
    apt-get install --no-install-recommends --yes \
    git-all libpq-dev gcc libc6-dev curl unzip \
    libgl1-mesa-glx libxt6 libglib2.0-0 \
    libqt5core5a \
    libxrender1 \
    && \
    rm -rf /var/lib/apt/lists/*

ENV PYTHONDONTWRITEBYTECODE 1
ENV PYTHONUNBUFFERED 1

# install_shapeworks.sh for DeepSSM python api. This must be run from within a conda environment
# install conda
ENV PATH=/opt/conda/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ENV LDFLAGS=-L/opt/conda/lib
RUN curl https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh -o /tmp/Miniconda3-latest-Linux-x86_64.sh \
    && bash /tmp/Miniconda3-latest-Linux-x86_64.sh -b -p /opt/conda \
    && ln -s /opt/conda/etc/profile.d/conda.sh /etc/profile.d/conda.sh \
    && echo ". /opt/conda/etc/profile.d/conda.sh" >> ~/.bashrc

# Only copy the setup.py, it will still force all install_requires to be installed,
# but find_packages() will find nothing (which is fine). When Docker Compose mounts the real source
# over top of this directory, the .egg-link in site-packages resolves to the mounted directory
# and all package modules are importable.

RUN curl --fail --location --retry 3 \
    https://github.com/SCIInstitute/ShapeWorks/releases/download/v6.7.0/ShapeWorks-v6.7.0-linux.tar.gz \
    --output /tmp/shapeworks.tgz && \
    echo '80cc1609dfac3cf18a3931ad340fe0630939f94501e3b7b8aeab063fc2df5737  /tmp/shapeworks.tgz' | sha256sum --check -
RUN mkdir /opt/shapeworks && \
    tar -zxvf /tmp/shapeworks.tgz -C /opt/shapeworks --strip-components 1 && \
    rm /tmp/shapeworks.tgz

COPY ./setup.py /opt/django-project/setup.py
COPY ./swcc/setup.py /opt/django-project/swcc/setup.py
COPY ./dev/worker-runtime-constraints.txt /opt/worker-runtime-constraints.txt
COPY ./dev/repair-itk-wheel-metadata.py /opt/repair-itk-wheel-metadata.py
ENV PIP_CONSTRAINT=/opt/worker-runtime-constraints.txt

# Run install_shapeworks.sh
SHELL ["conda", "run", "/bin/bash", "-c"]
RUN cd /opt/shapeworks && source install_shapeworks.sh && conda clean -t -y
SHELL ["conda", "run", "-n", "shapeworks", "bin/bash", "-c"]
RUN echo "conda activate shapeworks" >> ~/.bashrc

RUN python /opt/repair-itk-wheel-metadata.py && \
    pip install pip==24.3.1 click==8.2.1 && \
    pip install --editable /opt/django-project[dev] && \
    pip install --editable /opt/django-project/swcc

ENV PATH $PATH:/opt/shapeworks/bin
ENV LD_LIBRARY_PATH $LD_LIBRARY_PATH:/opt/shapeworks/lib

RUN pip install awscli

# The upstream installer can report validation warnings without failing. Reject
# an unusable Python environment before publishing a worker image.
# swcc source is normally mounted at runtime; expose it read-only for this check.
RUN --mount=type=bind,source=swcc,target=/validation-swcc \
    PYTHONPATH=/validation-swcc python -c "import shapeworks, DeepSSMUtils, torch, vtk, itk" && \
    python -m pip check

# Use a directory name which will never be an import name, as isort considers this as first-party.
WORKDIR /opt/django-project
ENTRYPOINT ["conda", "run", "--no-capture-output", "-n", "shapeworks"]
