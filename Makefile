
PREFIX = /usr/local

rsv: rsv.sh rsv.awk rsv-reader.py rsv.tsv plan.tsv
	cat rsv.sh > $@
	echo 'exit 0' >> $@
	echo "#EOF" >> $@
	tar cz rsv.awk rsv-reader.py rsv.tsv plan.tsv >> $@
	chmod +x $@

test: rsv.sh rsv-reader.py
	shellcheck -s sh rsv.sh
	python3 -m py_compile rsv-reader.py

clean:
	rm -f rsv

install: rsv
	mkdir -p $(DESTDIR)$(PREFIX)/bin
	cp -f rsv $(DESTDIR)$(PREFIX)/bin
	chmod 755 $(DESTDIR)$(PREFIX)/bin/rsv

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/rsv

.PHONY: test clean install uninstall

