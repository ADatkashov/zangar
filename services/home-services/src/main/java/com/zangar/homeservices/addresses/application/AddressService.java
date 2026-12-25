package com.zangar.homeservices.addresses.application;

import com.zangar.homeservices.addresses.api.client.AddressController.AddressInput;
import com.zangar.homeservices.addresses.api.client.AddressController.AddressView;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AddressService {
    static final int MAX_PER_USER = 10;

    public record Result(AddressView view, boolean created) {}

    private final JdbcClient jdbc;

    public AddressService(JdbcClient jdbc) { this.jdbc = jdbc; }

    public List<AddressView> list(String owner) {
        return jdbc.sql("SELECT id, label, street, apartment, latitude, longitude, entrance, floor, comment FROM user_address WHERE owner_subject = :o ORDER BY created_at, id")
                .param("o", owner)
                .query((rs, n) -> new AddressView(rs.getObject("id", UUID.class), rs.getString("label"), rs.getString("street"), rs.getString("apartment"),
                        (Double) rs.getObject("latitude"), (Double) rs.getObject("longitude"), rs.getString("entrance"), rs.getString("floor"), rs.getString("comment")))
                .list();
    }

    @Transactional
    public Result put(String owner, UUID id, AddressInput in) {
        String label = in.label() == null ? "" : in.label().strip();
        String street = in.street().strip();
        String apartment = in.apartment() == null ? "" : in.apartment().strip();
        if (street.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_address", "Street is required");
        if ((in.latitude() == null) != (in.longitude() == null)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_address", "Latitude and longitude go together");
        }
        String entrance = blank(in.entrance()), floor = blank(in.floor()), comment = blank(in.comment());
        // Serialize this user's writes so the limit cannot be exceeded by concurrent requests.
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", owner).query().singleRow();
        var existing = jdbc.sql("SELECT owner_subject FROM user_address WHERE id = :id").param("id", id).query(String.class).optional();
        if (existing.isPresent() && !existing.get().equals(owner)) throw notFound();
        boolean created = existing.isEmpty();
        if (created) {
            long n = jdbc.sql("SELECT count(*) FROM user_address WHERE owner_subject = :o").param("o", owner).query(Long.class).single();
            if (n >= MAX_PER_USER) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "address_limit", "At most " + MAX_PER_USER + " addresses");
            jdbc.sql("INSERT INTO user_address(id, owner_subject, label, street, apartment, latitude, longitude, entrance, floor, comment) "
                            + "VALUES (:id, :o, :l, :s, :a, :lat, :lon, :e, :f, :c)")
                    .param("id", id).param("o", owner).param("l", label).param("s", street).param("a", apartment)
                    .param("lat", in.latitude()).param("lon", in.longitude()).param("e", entrance).param("f", floor).param("c", comment).update();
        } else {
            jdbc.sql("UPDATE user_address SET label = :l, street = :s, apartment = :a, latitude = :lat, longitude = :lon, entrance = :e, floor = :f, "
                            + "comment = :c, updated_at = current_timestamp WHERE id = :id AND owner_subject = :o")
                    .param("id", id).param("o", owner).param("l", label).param("s", street).param("a", apartment)
                    .param("lat", in.latitude()).param("lon", in.longitude()).param("e", entrance).param("f", floor).param("c", comment).update();
        }
        return new Result(new AddressView(id, label, street, apartment, in.latitude(), in.longitude(), entrance, floor, comment), created);
    }

    /** Idempotent: deleting a missing address succeeds; another user's id changes nothing. */
    @Transactional
    public void delete(String owner, UUID id) {
        jdbc.sql("DELETE FROM user_address WHERE id = :id AND owner_subject = :o").param("id", id).param("o", owner).update();
    }

    private static String blank(String v) { return v == null || v.isBlank() ? null : v.strip(); }

    private static ApiException notFound() { return new ApiException(HttpStatus.NOT_FOUND, "address_not_found", "Address not found"); }
}
