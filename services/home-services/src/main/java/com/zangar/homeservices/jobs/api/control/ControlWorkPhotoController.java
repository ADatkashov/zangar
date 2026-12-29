package com.zangar.homeservices.jobs.api.control;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.jobs.application.WorkPhotoService;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Evidence photos of the job: control endpoints. */
@RestController
@RequestMapping("/api/v1")
class ControlWorkPhotoController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final WorkPhotoService service;

    ControlWorkPhotoController(WorkPhotoService service) {
        this.service = service;
    }

    @GetMapping("/control/booking-requests/{id}/photos")
    @PreAuthorize(ORDERS_READ)
    List<PhotoView> controlPhotos(@PathVariable UUID id) { return service.controlPhotos(id); }

    @GetMapping("/control/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize(ORDERS_READ)
    PhotoViewUrl controlPhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) { return service.controlPhotoUrl(id, photoId); }
}
