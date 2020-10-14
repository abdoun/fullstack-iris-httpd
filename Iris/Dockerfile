FROM store/intersystems/iris-community:2020.3.0.200.0

#RUN iris start IRIS
USER root
RUN apt-get update \
    && apt-get install -y mc \
    && apt-get -y install nano

USER ${ISC_PACKAGE_MGRUSER}
