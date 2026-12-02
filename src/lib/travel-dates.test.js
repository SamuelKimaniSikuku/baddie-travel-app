import {expect,it} from 'vitest';
import {todayLocal,formatTravelDates,travelDateIssue} from './travel-dates';
it('validates current, ongoing, missing, and reversed travel dates',()=>{
 const today='2026-12-02';
 expect(travelDateIssue('Bali','2026-12-01','2026-12-03',today)).toBeNull();
 expect(travelDateIssue('Bali','2026-10-01','2026-10-03',today)).toMatch(/ended/);
 expect(travelDateIssue('Bali','2027-01-03','2027-01-01',today)).toMatch(/return/);
 expect(travelDateIssue('Bali','','',today)).toMatch(/departure/);
 expect(travelDateIssue('','','',today)).toBeNull();
 expect(travelDateIssue('','2027-01-01','',today)).toMatch(/destination/);
});
it('includes years and uses local calendar dates without shifting them',()=>{
 expect(formatTravelDates('2026-12-31','2027-01-02')).toBe('Dec 31, 2026 – Jan 2, 2027');
 expect(todayLocal(new Date(2026,11,2,23))).toBe('2026-12-02');
});
