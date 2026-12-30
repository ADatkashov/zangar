package com.zangar.dbrouting.globalcopy;

/**
 * Reconciliation of one table: how many rows each side has and a checksum over their row hashes. It carries no keys
 * and no values, so it can be printed and logged.
 */
public record TableCheck(String table, int sourceRows, int copyRows, String sourceChecksum, String copyChecksum,
                         int missing, int extra, int different) {
    public boolean matches() {
        return sourceRows == copyRows && sourceChecksum.equals(copyChecksum) && missing == 0 && extra == 0
                && different == 0;
    }

    @Override
    public String toString() {
        return table + " source=" + sourceRows + "/" + sourceChecksum + " copy=" + copyRows + "/" + copyChecksum
                + (matches() ? " OK" : " MISMATCH missing=" + missing + " extra=" + extra + " different=" + different);
    }
}
