package com.zangar.homeservices.addresses.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.addresses.application.AddressModels.AddressInput;
import com.zangar.homeservices.addresses.application.AddressModels.AddressView;
import com.zangar.homeservices.addresses.infrastructure.AddressRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AddressService {
    static final int MAX_PER_USER = 10;

    public record Result(AddressView view, boolean created) {}

    private final AddressRepository addresses;

    private final GlobalSync global;

    public AddressService(AddressRepository addresses, GlobalSync global) {
        this.addresses = addresses;
        this.global = global;
    }

    public List<AddressView> list(String owner) {
        return addresses.list(owner);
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
        addresses.lockOwner(owner);
        var existing = addresses.ownerOf(id);
        if (existing.isPresent() && !existing.get().equals(owner)) throw notFound();
        boolean created = existing.isEmpty();
        if (created) {
            long n = addresses.count(owner);
            if (n >= MAX_PER_USER) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "address_limit", "At most " + MAX_PER_USER + " addresses");
            addresses.insert(id, owner, label, street, apartment, in, entrance, floor, comment);
        } else {
            addresses.update(id, owner, label, street, apartment, in, entrance, floor, comment);
        }
        global.changed(GlobalSync.Record.ADDRESS, id);
        return new Result(new AddressView(id, label, street, apartment, in.latitude(), in.longitude(), entrance, floor, comment), created);
    }

    /** Idempotent: deleting a missing address succeeds; another user's id changes nothing. */
    @Transactional
    public void delete(String owner, UUID id) {
        addresses.delete(owner, id);
        global.changed(GlobalSync.Record.ADDRESS, id);
    }

    private static String blank(String v) { return v == null || v.isBlank() ? null : v.strip(); }

    private static ApiException notFound() { return new ApiException(HttpStatus.NOT_FOUND, "address_not_found", "Address not found"); }
}
