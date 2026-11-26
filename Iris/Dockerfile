FROM containers.intersystems.com/intersystems/iris-community:2026.3

#RUN iris start IRIS
USER root
RUN apt-get update \
    && apt-get install -y mc \
    && apt-get -y install nano

USER ${ISC_PACKAGE_MGRUSER}
