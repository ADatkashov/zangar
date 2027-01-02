"""`unittest discover` that also writes a JUnit XML file. Exit code is that of the test run."""
import argparse
import sys
import time
import unittest
import xml.etree.ElementTree as ET


class Result(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.records, self._started, self._broken = [], 0.0, False

    def _record(self, test, tag=None, message=''):
        self.records.append((test.id(), time.monotonic() - self._started if self._started else 0.0, tag, message))

    def startTest(self, test):
        self._started, self._broken = time.monotonic(), False
        super().startTest(test)

    def addSuccess(self, test):
        super().addSuccess(test)
        if not self._broken:
            self._record(test)

    def addFailure(self, test, err):
        super().addFailure(test, err)
        self._record(test, 'failure', self._exc_info_to_string(err, test))

    def addError(self, test, err):
        super().addError(test, err)
        self._record(test, 'error', self._exc_info_to_string(err, test))

    def addSkip(self, test, reason):
        super().addSkip(test, reason)
        self._record(test, 'skipped', reason)

    def addSubTest(self, test, subtest, err):
        super().addSubTest(test, subtest, err)
        if err is not None:
            self._broken = True
            self.records.append((subtest.id(), 0.0, 'failure', self._exc_info_to_string(err, test)))

    def addExpectedFailure(self, test, err):
        super().addExpectedFailure(test, err)
        self._record(test, 'skipped', 'expected failure: behaviour not verified')

    def addUnexpectedSuccess(self, test):
        super().addUnexpectedSuccess(test)
        self._record(test, 'failure', 'unexpected success')


def _clean(text):
    return ''.join(c if c in '\t\n\r' or ' ' <= c <= '\ud7ff' or '\ue000' <= c <= '\ufffd' else '?' for c in text)


def write_junit(records, path):
    suite = ET.Element('testsuite', name='unittest', tests=str(len(records)))
    for test_id, duration, tag, message in records:
        classname, _, name = test_id.partition(' ')[0].rpartition('.')
        if ' ' in test_id:  # sub-test or class fixture error: keep the full identity
            name = f"{name} {test_id.partition(' ')[2]}"
        case = ET.SubElement(suite, 'testcase', classname=_clean(classname), name=_clean(name),
                             time=f'{duration:.3f}')
        if tag:
            ET.SubElement(case, tag, message=_clean(message)[-2000:])
    ET.ElementTree(suite).write(path, encoding='utf-8', xml_declaration=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('-s', '--start', required=True)
    parser.add_argument('-p', '--pattern', default='test*.py')
    parser.add_argument('-o', '--out', required=True)
    args = parser.parse_args(argv)
    suite = unittest.defaultTestLoader.discover(args.start, pattern=args.pattern)
    result = unittest.TextTestRunner(resultclass=Result, verbosity=1).run(suite)
    write_junit(result.records, args.out)
    return 0 if result.wasSuccessful() and result.testsRun else 1


if __name__ == '__main__':
    sys.exit(main())
