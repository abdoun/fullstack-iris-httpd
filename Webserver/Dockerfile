FROM containers.intersystems.com/intersystems/iris-community:2020.3.0.221.0
FROM httpd

COPY ./conf/httpd.conf /usr/local/apache2/conf/httpd.conf

COPY --from=0 ./usr/irissys/csp/bin /opt/cspgateway/bin/
COPY ./csp/CSP.ini /opt/cspgateway/bin/CSP.ini
COPY ./csp/CSP.log /opt/cspgateway/bin/CSP.log


#Here is where you'd copy your application files in
COPY ./html/ /usr/local/apache2/htdocs/

#RUN chmod -R 777 /usr/local/apache2/conf/
COPY ./ssl/ /usr/local/apache2/conf/ssl_cert/

#COPY ./ssl/lx-pag-idev01_cert.pem /usr/local/apache2/conf/server.crt
#COPY ./ssl/lx-pag_idev01_key.key /usr/local/apache2/conf/server.key
#RUN chmod -R 755 /usr/local/apache2/conf/
COPY ./conf/httpd-ssl.conf /usr/local/apache2/conf/extra/httpd-ssl.conf

USER root
#RUN apachectl –k restart
RUN chmod +x /usr/local/apache2/conf/ssl_cert/passphrase.sh
RUN apt-get update \
    && apt-get install -y mc \
    && apt-get -y install nano


WORKDIR /opt/cspgateway
RUN chown ${ISC_PACKAGE_MGRUSER}:${ISC_PACKAGE_IRISGROUP} /opt/cspgateway
RUN chmod -R 777 /opt/cspgateway

USER ${ISC_PACKAGE_MGRUSER}
