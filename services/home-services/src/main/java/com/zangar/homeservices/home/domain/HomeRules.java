package com.zangar.homeservices.home.domain;

/** Product rules of the Home blocks. */
public final class HomeRules {
    /** "Popular" ranks by the orders of this many days; older orders only break ties. */
    public static final int DEMAND_WINDOW_DAYS = 90;
    /** A service counts as new for this long. */
    public static final int NEW_SERVICE_DAYS = 90;
    /** How many recently viewed services are kept per customer, and how many a guest may send. */
    public static final int VIEW_HISTORY = 50;
    public static final int MAX_LIMIT = 20;

    private HomeRules() {}
}
