package com.zangar.aitower.task.domain;

import java.util.List;

/** Path leases: two runs never work on the same file or directory tree. There is no global lock. */
public final class Resources {
    private Resources() {}

    public static boolean overlap(List<String> left, List<String> right) {
        return left.stream().anyMatch(a -> right.stream().anyMatch(b -> covers(a, b) || covers(b, a)));
    }

    private static boolean covers(String parent, String child) {
        String dir = parent.endsWith("/") ? parent : parent + "/";
        return parent.equals(child) || child.startsWith(dir);
    }
}
